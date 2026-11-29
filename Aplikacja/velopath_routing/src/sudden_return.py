from typing import Any, Hashable

from src.astar import PathNotFoundError, astar
from src.osm_tags import city_bike_edge_weight, compute_edge_weight, mountain_bike_edge_weight

def _path_to_edges(path: list[Hashable]) -> set[tuple[Hashable, Hashable]]:
    return {(path[i], path[i + 1]) for i in range(len(path) - 1)}

def _edge_base_weight(
    attributes: dict[str, Any],
    weight_mode: str = "length",
    *,
    is_reverse: bool = False,
    oneway_penalty: float = float("inf")
) -> float:
    if weight_mode == "city_bike":
        return city_bike_edge_weight(
            data = attributes,
            is_reverse = is_reverse,
            oneway_penalty = oneway_penalty
        )
    elif weight_mode == "mountain_bike":
        return mountain_bike_edge_weight(
            data = attributes,
            is_reverse = is_reverse,
            oneway_penalty = oneway_penalty
        )
    elif weight_mode in {"osm_tags", "surface_weight"}:
        return compute_edge_weight(
            data = attributes,
            base_weight = float(attributes.get("length", 1.0)),
            is_reverse = is_reverse,
            oneway_penalty = oneway_penalty
        )
    return float(attributes.get(weight_mode, 1.0))

def generate_sudden_return_path(
    graph: Any,
    current_node_id: Hashable,
    start_node_id: Hashable,
    driven_path: list[Hashable],
    *,
    weight: str = "city_bike",
    reuse_penalty_multiplier: float = 1.5,
    penalize_both_directions: bool = True,
    oneway_penalty: float = float("inf")
) -> tuple[list[Hashable], float]:
    used_edges = _path_to_edges(driven_path)
    temp_attribute = "_return_weight"
    modified_edges: list[tuple[Hashable, Hashable, Hashable]] = []

    try:
        for u, v, key, attributes in graph.edges(keys = True, data = True):
            return_weight = _edge_base_weight(
                attributes = attributes,
                weight_mode = weight,
                is_reverse = False,
                oneway_penalty = oneway_penalty
            )

            is_used = (u, v) in used_edges or (penalize_both_directions and (v, u) in used_edges)
            if is_used and return_weight != float("inf"):
                return_weight = return_weight * reuse_penalty_multiplier

            attributes[temp_attribute] = return_weight
            modified_edges.append((u, v, key))

        return astar(
            graph = graph,
            source_node_id = current_node_id,
            target_node_id = start_node_id,
            weight = temp_attribute
        )
    except PathNotFoundError:
        raise
    finally:
        for u, v, key in modified_edges:
            graph[u][v][key].pop(temp_attribute, None)