import networkx as nx

from typing import Any, Hashable

class RouteStatsError(RuntimeError):
    """Route stats computing error"""

def compute_route_stats(
    graph: nx.MultiDiGraph,
    path: list[Hashable],
    weight: str = "length"
) -> dict[str, Any]:
    total_distance_m = 0.0
    total_weight = 0.0
    total_ascent_m = 0.0
    total_descent_m = 0.0
    total_surface_distance_m: dict[str, float] = {}

    for u, v in zip(path, path[1:]):
        if u not in graph.nodes or v not in graph.nodes:
            raise RouteStatsError("The path includes incorrect nodes outside the graph.")
        edge_data = graph.get_edge_data(u, v) or {}
        attributes = next(iter(edge_data.values())) if isinstance(next(iter(edge_data.values()), None), dict) else edge_data

        length_m = float(attributes.get("length", 1.0))
        edge_weight = float(attributes.get(weight, length_m))
        total_distance_m += length_m
        total_weight += edge_weight
        
        surface_type = str(attributes.get("surface") or "unknown")
        if surface_type not in total_surface_distance_m:
            total_surface_distance_m[surface_type] = 0.0
        total_surface_distance_m[surface_type] += length_m

        elevation_gain = attributes.get("elevation_gain")
        if elevation_gain is not None:
            elevation_gain_value = float(elevation_gain)
            total_ascent_m += max(0.0, elevation_gain_value)
            total_descent_m += max(0.0, -elevation_gain_value)
        else:
            u_elevation = graph.nodes[u].get("elevation")
            v_elevation = graph.nodes[v].get("elevation")
            if u_elevation is not None and v_elevation is not None:
                elevation_diff = float(v_elevation) - float(u_elevation)
                total_ascent_m += max(0.0, elevation_diff)
                total_descent_m += max(0.0, -elevation_diff)

    surface_percentage = {
        surface_type: (100.0 * distance / total_distance_m) if total_distance_m > 0 else 0.0
        for surface_type, distance in total_surface_distance_m.items()
    }

    return {
        "total_distance_m": total_distance_m,
        "total_weight": total_weight,
        "total_ascent_m": total_ascent_m,
        "total_descent_m": total_descent_m,
        "total_surface_distance_m": total_surface_distance_m,
        "surface_percentage": surface_percentage
    }