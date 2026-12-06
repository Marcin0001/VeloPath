from __future__ import annotations

from typing import Any, Hashable
import networkx as nx

def build_flutter_map_route_payload(
    graph: nx.MultiDiGraph,
    path: list[Hashable] | tuple[Hashable, ...],
    *,
    name: str = "Route",
    include_elevation: bool = False
) -> dict[str, Any]:
    if not path:
        raise ValueError("Path cannot be empty.")

    points: list[dict[str, float]] = []
    for node_id in path:
        if node_id not in graph.nodes:
            raise KeyError(f"Node \"{node_id}\" is missing in graph.")

        node = graph.nodes[node_id]
        if "x" not in node or "y" not in node:
            raise ValueError(f"Node \"{node_id}\" is missing x and y coordinates.")

        point: dict[str, float] = {
            "lat": float(node["y"]),
            "lon": float(node["x"])
        }

        if include_elevation and node.get("elevation") is not None:
            point["elevation"] = float(node["elevation"])
        
        points.append(point)

    return {
        "name": name,
        "points": points,
        "bounds": {
            "minLat": min(p["lat"] for p in points),
            "maxLat": max(p["lat"] for p in points),
            "minLon": min(p["lon"] for p in points),
            "maxLon": max(p["lon"] for p in points)
        }
    }