from __future__ import annotations

import math
from typing import Any,Hashable,Literal

from fastapi import FastAPI,Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from src.astar import PathNotFoundError, _single_edge_cost, haversine_distance_m
from src.flutter_map_exporter import build_flutter_map_route_payload
from src.gps_snapping import snap_gps_to_nearest_node
from src.gpx_exporter import build_gpx_xml
from src.graph_loader import GraphLoadError, clean_osm_graph, fetch_bike_graph
from src.loop import LoopNotFoundError, generate_loop_variants
from src.osm_tags import normalize_edge_tags
from src.route_stats import compute_route_stats
from src.sudden_return import generate_sudden_return_path


MAX_SNAP_DISTANCE_M = 300.0

PROFILE_TO_WEIGHT: dict[str, str] = {
    "city": "city_bike",
    "city_bike": "city_bike",
    "mountain": "mountain_bike",
    "mtb": "mountain_bike",
    "gravel": "mountain_bike",
    "mountain_bike": "mountain_bike",
}

AVG_SPEED_KMH: dict[str, float] = {
    "city_bike": 18.0,
    "mountain_bike": 15.0,
}

GRAVEL_SURFACES = {
    "gravel",
    "fine_gravel",
    "compacted",
    "unpaved",
    "dirt",
    "ground",
    "earth",
    "grass",
    "mud",
    "sand",
    "woodchips",
}

app = FastAPI(title="VeloPath Routing API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

class ApiRouteError(Exception):
    def __init__(
            self,
            status_code: int,
            error_code: str,
            message: str,
            extra: dict[str,Any] | None = None,
    ) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.error_code = error_code
        self.message = message
        self.extra = extra or {}
@app.exception_handler(ApiRouteError)
async def handle_api_route_error(_: Request, exc: ApiRouteError) -> JSONResponse:
    return JSONResponse(
        status_code=exc.status_code,
        content={"error_code": exc.error_code, "message": exc.message, **exc.extra},
    )

class LatLonPoint(BaseModel):
    lat: float = Field(..., ge=-90.0, le=90.0)
    lon: float = Field(..., ge=-180.0, le=180.0)

class AvoidedZone(LatLonPoint):
    radius_m: float = Field(default=45.0, gt=0.0, le=5000.0)

BikeProfileInput = Literal[
    "city", "city_bike", "mountain", "mtb", "gravel", "mountain_bike"
]

class LoopRouteRequest(BaseModel):
    start_lat: float = Field(..., ge=-90.0, le=90.0)
    start_lon: float = Field(..., ge=-180.0, le=180.0)
    distance_km: float = Field(..., ge=1.0, le=150.0)
    profile: BikeProfileInput = "city"
    n_waypoints: int = Field(default=3, ge=1, le=5)
    avoided_points: list[AvoidedZone] = Field(default_factory=list)


class ReturnRouteRequest(BaseModel):
    start_lat: float = Field(..., ge=-90.0, le=90.0)
    start_lon: float = Field(..., ge=-180.0, le=180.0)
    current_lat: float = Field(..., ge=-90.0, le=90.0)
    current_lon: float = Field(..., ge=-180.0, le=180.0)
    profile: BikeProfileInput = "city"
    driven_points: list[LatLonPoint] = Field(default_factory=list)
    avoided_points: list[AvoidedZone] = Field(default_factory=list)

def _normalize_str_tag(value: Any) -> str | None:
    if isinstance(value, list):
        value = value[0] if value else None
    if value is None:
        return None
    normalized = str(value).strip().lower()
    return normalized or None

def _has_cycleway_tag(attrs: dict[str,Any])->bool:
    for key in ("cycleway", "cycleway:left", "cycleway:right","cycleway:both"):
        val = _normalize_str_tag(attrs.get(key))
        if val and val not in {"no", "none", "separate"}:
            return True
    return False

def _classify_edge_surface(attrs: dict[str,Any])-> str:
    tags = normalize_edge_tags(attrs)
    highway = tags.get("highway")
    surface = tags.get("surface")
    bicycle = _normalize_str_tag(attrs.get("bicycle"))

    if highway == "cycleway" or bicycle == "designated" or _has_cycleway_tag(attrs):
        return "bike_path"
    if surface in GRAVEL_SURFACES or highway in {"track","path","bridleway"}:
        return "forest_gravel"
    return "general_road"

def _select_best_edge_attrs(
        graph: Any, u: Hashable, v: Hashable, weight_mode: str
) -> dict[str,Any]:
    edge_dict = graph.get_edge_data(u,v) or {}
    if not edge_dict:
        return {}
    first_val = next(iter(edge_dict.values()))
    if not isinstance(first_val, dict):
        return edge_dict

    best_attrs = first_val
    best_cost = float("inf")
    for attrs in edge_dict.values():
        cost = _single_edge_cost(attrs, weight=weight_mode)
        if cost < best_cost:
            best_cost = cost
            best_attrs = attrs
    return best_attrs

def _edge_coords_lat_lon(
        graph: Any, u:Hashable, v: Hashable, attrs: dict[str,Any]
) -> list[tuple[float,float]]:
    geom = attrs.get("geometry")
    if geom is not None and hasattr(geom,"coords"):
        coords = [(float(lat), float(lon)) for lon, lat in geom.coords]
        if len(coords) >= 2:
            u_node = graph.nodes[u]
            start_lat, start_lon = float(u_node["y"]), float(u_node["x"])
            dist_start = haversine_distance_m(
                start_lat, start_lon, coords[0][0], coords[0][1]
            )
            dist_end = haversine_distance_m(
                start_lat, start_lon, coords[-1][0], coords[-1][1]
            )
            if dist_end < dist_start:
                coords.reverse()
            return coords
    u_node, v_node = graph.nodes[u], graph.nodes[v]
    return [
        (float(u_node["y"]),float(u_node["x"])),
        (float(v_node["y"]),float(v_node["x"]))
    ]

def _point_to_segment_distance_m(
    plat: float,
    plon: float,
    lat1: float,
    lon1: float,
    lat2: float,
    lon2: float,
) -> float:
    m_per_deg_lat = 111320.0
    m_per_deg_lon = 111320.0 * max(math.cos(math.radians(plat)),0.01)

    ax = (lon1 - plon) * m_per_deg_lon
    ay = (lat1 - plat) * m_per_deg_lat
    bx = (lon2 - plon) * m_per_deg_lon
    by = (lat2 - plat) * m_per_deg_lat

    dx = bx - ax
    dy = by - ay
    
    seg_len_sq = dx*dx + dy*dy
    if seg_len_sq == 0.0:
        return math.hypot(ax,ay)
    t = max(0.0, min(1.0,-(ax*dx + ay*dy) / seg_len_sq))
    return math.hypot(ax + t*dx, ay + t*dy)

def _remove_avoided_zones(graph: Any, avoided_points: list[AvoidedZone]) ->Any:
    working_graph = graph.copy()
    if not avoided_points:
        return working_graph

    edges_to_remove: list[tuple[Hashable,Hashable,Hashable]] = []

    for u, v, key, attrs in working_graph.edges(keys=True,data=True):
        coords = _edge_coords_lat_lon(working_graph,u,v,attrs)
        intersects = False

        for zone in avoided_points:
            for(lat1,lon1), (lat2,lon2) in zip(coords,coords[1:]):
                dist_m = _point_to_segment_distance_m(
                    zone.lat, zone.lon, lat1, lon1, lat2, lon2
                )
                if dist_m <= zone.radius_m:
                    intersects = True
                    break
            if intersects: 
                break
        if intersects:
            edges_to_remove.append((u,v,key))
    if edges_to_remove:
        working_graph.remove_edges_from(edges_to_remove)
    return working_graph

def _compute_three_way_percents(surface_meters: dict[str,float])-> dict[str,int]:
    total = sum(surface_meters.values())
    if total <= 0:
        return {"bike_path": 0, "forest_gravel":0, "general_road":0}
    keys = ("bike_path","forest_gravel","general_road")
    raw = {k: (surface_meters.get(k,0.0)/total)*100.0 for k in keys}
    rounded = {k: int(math.floor(raw[k])) for k in keys}
    remainder = 100 - sum(rounded.values())

    for k in sorted(
        keys, key=lambda key: raw[key] - rounded[key], reverse=True
    )[:remainder]:
        rounded[k]+=1
    return rounded

def _build_route_response(
    graph: Any,
    path: list[Hashable],
    *,
    name: str,
    weight_mode: str,
    profile_label: str,
) -> dict[str,Any]:
    stats = compute_route_stats(graph=graph,path=path,weight=weight_mode)
    payload = build_flutter_map_route_payload(
        graph=graph, path=path, name=name, include_elevation=True
    )
    segments: list[dict[str,Any]] = []
    surface_meters = {"bike_path": 0.0, "forest_gravel":0.0, "general_road":0.0}
    all_lats: list[float] = []
    all_lons: list[float] = []

    for u, v in zip(path, path[1:]):
        attrs = _select_best_edge_attrs(graph,u,v,weight_mode)
        surface_type = _classify_edge_surface(attrs)
        length_m = float(attrs.get("length", 1.0) or 1.0)
        surface_meters[surface_type] += length_m

        coords = _edge_coords_lat_lon(graph,u,v,attrs)
        edge_points = [
            {"lat": round(lat,6), "lon":round(lon,6)} for lat,lon in coords
        ]

        if segments and segments[-1]["surface_type"] == surface_type:
            segments[-1]["points"].extend(edge_points[1:])
        else:
            segments.append({"surface_type": surface_type, "points": edge_points})

        for lat, lon in coords:
            all_lats.append(lat)
            all_lons.append(lon)
    percents = _compute_three_way_percents(surface_meters)
    distance_km = round(stats["total_distance_m"]/1000.0,2)
    avg_speed = AVG_SPEED_KMH[weight_mode]
    estimated_duration_min = (
        max(1,round((distance_km/avg_speed)*60)) if distance_km>0 else 0
    )
    raw_elevations = [
        round(float(p["elevation"]),1)
        for p in payload["points"]
        if p.get("elevation") is not None
    ]
    if len(raw_elevations) > 24:
        step = (len(raw_elevations)-1) / 23
        elevation_profile = [raw_elevations[round(i*step)] for i in range(24)]
    else:
        elevation_profile = raw_elevations
    bounds = (
        {
            "minLat" : min(all_lats),
            "maxLat" : max(all_lats),
            "minLon" : min(all_lons),
            "maxLon" : max(all_lons),
        }
        if all_lats and all_lons
        else payload["bounds"]
    )

    return {
        "name": name,
        "profile": profile_label,
        "bounds": bounds,
        "segments": segments,
        "distance_km": distance_km,
        "estimated_duration_min": estimated_duration_min,
        "elevation_gain_m": round(stats["total_ascent_m"]),
        "elevation_descent_m": round(stats["total_descent_m"]),
        "elevation_profile": elevation_profile,
        "bike_path_percent": percents["bike_path"],
        "forest_gravel_percent": percents["forest_gravel"],
        "road_percent": percents["general_road"],
        "raw_surface_percentage": {
            k: round(v, 1) for k, v in stats["surface_percentage"].items()
        },
    }

def _compute_loop_graph_and_path(
    req: LoopRouteRequest,
) -> tuple[Any, list[Hashable], str]:
    weight_mode = PROFILE_TO_WEIGHT[req.profile]
    try:
        raw_graph = fetch_bike_graph(
            lat=req.start_lat,
            lon=req.start_lon,
            target_distance_km=req.distance_km,
            clean_graph=False,
        )
    except GraphLoadError as exc:
        raise ApiRouteError(
            status_code=503,
            error_code="MAP_DATA_UNAVAILABLE",
            message=f"Nie udało się pobrać danych mapy OSM: {exc}",
        ) from exc

    start_node, snap_distance_m = snap_gps_to_nearest_node(
        graph=raw_graph,
        lat=req.start_lat,
        lon=req.start_lon,
        return_distance=True,
    )
    if snap_distance_m > MAX_SNAP_DISTANCE_M:
        raise ApiRouteError(
            status_code=422,
            error_code="NO_ROAD_NEARBY",
            message="Brak przejezdnej drogi rowerowej w pobliżu punktu startu.",
            extra={"snap_distance_m": round(snap_distance_m, 1)},
        )

    working_graph = _remove_avoided_zones(raw_graph, req.avoided_points)
    if req.avoided_points and working_graph.degree(start_node) == 0:
        raise ApiRouteError(
            status_code=422,
            error_code="AVOID_BLOCKS_START",
            message="Strefa wykluczenia blokuje wszystkie drogi przy punkcie startu.",
        )

    working_graph = clean_osm_graph(
        graph=working_graph, protected_nodes=set(), start_node=start_node
    )
    if start_node not in working_graph or working_graph.number_of_nodes() < 4:
        raise ApiRouteError(
            status_code=422,
            error_code="CANNOT_CLOSE_LOOP",
            message="Po zastosowaniu wykluczeń w tej okolicy nie da się zamknąć pętli.",
        )

    try:
        variants = generate_loop_variants(
            graph=working_graph,
            start_node_id=start_node,
            target_distance_m=req.distance_km * 1000.0,
            n_waypoints=req.n_waypoints,
            weight=weight_mode,
            max_variants=1,
            enable_fallback=True,
        )
    except (LoopNotFoundError, PathNotFoundError, ValueError) as exc:
        raise ApiRouteError(
            status_code=422,
            error_code="CANNOT_CLOSE_LOOP",
            message="Nie udało się wyznaczyć pętli o podanych parametrach w tym obszarze.",
        ) from exc

    if not variants or len(variants[0].path) < 2:
        raise ApiRouteError(
            status_code=422,
            error_code="CANNOT_CLOSE_LOOP",
            message="Nie udało się wyznaczyć pętli o podanych parametrach w tym obszarze.",
        )

    return working_graph, variants[0].path, weight_mode

@app.get("/api/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/api/route/loop")
def generate_loop_endpoint(req: LoopRouteRequest) -> dict[str, Any]:
    working_graph, best_path, weight_mode = _compute_loop_graph_and_path(req)
    return _build_route_response(
        graph=working_graph,
        path=best_path,
        name="Wyznaczona pętla",
        weight_mode=weight_mode,
        profile_label=req.profile,
    )


@app.post("/api/route/return")
def generate_return_endpoint(req: ReturnRouteRequest) -> dict[str, Any]:
    weight_mode = PROFILE_TO_WEIGHT[req.profile]
    mid_lat = (req.start_lat + req.current_lat) / 2.0
    mid_lon = (req.start_lon + req.current_lon) / 2.0
    direct_dist_km = (
        haversine_distance_m(
            req.start_lat, req.start_lon, req.current_lat, req.current_lon
        )
        / 1000.0
    )

    fetch_distance_km = max(3.0, (direct_dist_km / 2.0 + 1.0) / 0.45)

    try:
        raw_graph = fetch_bike_graph(
            lat=mid_lat,
            lon=mid_lon,
            target_distance_km=fetch_distance_km,
            clean_graph=False,
        )
    except GraphLoadError as exc:
        raise ApiRouteError(
            status_code=503,
            error_code="MAP_DATA_UNAVAILABLE",
            message=f"Nie udało się pobrać danych mapy OSM: {exc}",
        ) from exc

    start_node, start_dist = snap_gps_to_nearest_node(
        graph=raw_graph,
        lat=req.start_lat,
        lon=req.start_lon,
        return_distance=True,
    )
    current_node, current_dist = snap_gps_to_nearest_node(
        graph=raw_graph,
        lat=req.current_lat,
        lon=req.current_lon,
        return_distance=True,
    )
    if start_dist > MAX_SNAP_DISTANCE_M or current_dist > MAX_SNAP_DISTANCE_M:
        raise ApiRouteError(
            status_code=422,
            error_code="NO_ROAD_NEARBY",
            message="Brak przejezdnej drogi rowerowej w pobliżu punktu startu lub bieżącej pozycji.",
        )

    working_graph = _remove_avoided_zones(raw_graph, req.avoided_points)
    working_graph = clean_osm_graph(
        graph=working_graph,
        protected_nodes={start_node, current_node},
        start_node=None,
    )

    driven_path: list[Hashable] = []
    for pt in req.driven_points:
        node = snap_gps_to_nearest_node(
            graph=working_graph, lat=pt.lat, lon=pt.lon, return_distance=False
        )
        if not driven_path or driven_path[-1] != node:
            driven_path.append(node)

    try:
        return_path, _ = generate_sudden_return_path(
            graph=working_graph,
            current_node_id=current_node,
            start_node_id=start_node,
            driven_path=driven_path,
            weight=weight_mode,
        )
    except PathNotFoundError as exc:
        raise ApiRouteError(
            status_code=422,
            error_code="CANNOT_CLOSE_LOOP",
            message="Nie udało się wyznaczyć trasy powrotnej przy obecnych wykluczeniach.",
        ) from exc

    return _build_route_response(
        graph=working_graph,
        path=return_path,
        name="Powrót do startu",
        weight_mode=weight_mode,
        profile_label=req.profile,
    )


@app.post("/api/route/gpx")
def export_gpx_endpoint(req: LoopRouteRequest) -> Response:
    working_graph, best_path, _ = _compute_loop_graph_and_path(req)
    gpx_xml = build_gpx_xml(
        graph=working_graph,
        path=best_path,
        name="VeloPath Loop",
        include_elevation=True,
    )
    return Response(
        content=gpx_xml,
        media_type="application/gpx+xml",
        headers={"Content-Disposition": 'attachment; filename="velopath_route.gpx"'},
    )