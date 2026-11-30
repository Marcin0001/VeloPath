import heapq
import math
from typing import Any, Hashable
from src.osm_tags import compute_edge_weight, city_bike_edge_weight, mountain_bike_edge_weight, is_oneway

class PathNotFoundError(ValueError):
    """No path between given nodes"""

def haversine_distance_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    earth_radius_m = 6371000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    phi_delta = math.radians(lat2 - lat1)
    lambda_delta = math.radians(lon2 - lon1)

    a = math.sin(phi_delta / 2.0) ** 2 + math.cos(phi1) * math.cos(phi2) * (math.sin(lambda_delta / 2.0) ** 2)

    return 2.0 * earth_radius_m * math.asin(math.sqrt(max(min(a, 1.0), 0.0)))

def _heuristic(graph: Any, u_node_id: Hashable, target_node_id: Hashable) -> float:
    u_node = graph.nodes[u_node_id]
    target_node = graph.nodes[target_node_id]
    return haversine_distance_m(u_node["y"], u_node["x"], target_node["y"], target_node["x"])

def _single_edge_cost(
    attributes: dict[str, Any],
    weight: str,
    oneway_penalty: float = float("inf")
) -> float:
    is_reverse = bool(attributes.get("is_reverse", False))
    
    if weight in {"osm_tags", "surface_weight"}:
        base_weight = float(attributes.get("length", 1.0))
        return float(
            compute_edge_weight(
                data = attributes,
                base_weight = base_weight,
                is_reverse = is_reverse,
                oneway_penalty = oneway_penalty
            )
        )
    elif weight == "city_bike":
        return float(
            city_bike_edge_weight(
                data = attributes,
                is_reverse = is_reverse,
                oneway_penalty = oneway_penalty
            )
        )
    elif weight == "mountain_bike":
        return float(
            mountain_bike_edge_weight(
                data = attributes,
                is_reverse = is_reverse,
                oneway_penalty = oneway_penalty
            )
        )
    return float(attributes.get(weight, 1.0))

def _min_edge_weight(
    graph: Any,
    u_node_id: Hashable,
    v_node_id: Hashable,
    weight: str = "length",
    oneway_penalty: float = float("inf")
) -> float | None:
    edge_data = graph.get_edge_data(u_node_id, v_node_id)
    if edge_data is None:
        return None
    if not edge_data:
        return 1.0

    first_val = next(iter(edge_data.values()))
    if isinstance(first_val, dict):
        weights = [
            _single_edge_cost(
                attributes = attributes,
                weight = weight,
                oneway_penalty = oneway_penalty
            ) for attributes in edge_data.values()
        ]
    else:
        weights = [
            _single_edge_cost(
                attributes = edge_data,
                weight = weight,
                oneway_penalty = oneway_penalty
            )
        ]

    return min(weights) if weights else None

def _add_reversed_oneway_edges(graph: Any) -> Any:
    extended_graph = graph.copy()
    for u, v, data in list(graph.edges(data = True)):
        if is_oneway(data.get("oneway", False)) and not extended_graph.has_edge(v, u):
            reversed_attributes = dict(data)
            reversed_attributes["is_reverse"] = True
            extended_graph.add_edge(v, u, **reversed_attributes)
    return extended_graph

def _add_all_reversed_edges(graph: Any) -> Any:
    extended_graph = graph.copy()
    for u, v, data in list(graph.edges(data = True)):
        if not extended_graph.has_edge(v, u):
            reversed_attributes = dict(data)
            reversed_attributes["oneway"] = True
            reversed_attributes["is_reverse"] = True
            extended_graph.add_edge(v, u, **reversed_attributes)
    return extended_graph

def _astar_single_leg(
    graph: Any,
    source_node_id: Hashable,
    target_node_id: Hashable,
    weight: str = "length",
    oneway_penalty: float = float("inf"),
    forbidden_turns: set[tuple[Hashable, Hashable, Hashable]] | None = None
) -> tuple[list[Hashable], float]:
    if source_node_id not in graph or target_node_id not in graph:
        raise PathNotFoundError("Source or target node doesn't exist in the graph.")

    if source_node_id == target_node_id:
        return [source_node_id], 0.0

    forbidden = forbidden_turns or set()
    start_state: tuple[Hashable | None, Hashable] = (None, source_node_id)

    counter = 0
    open_heap: list[tuple[float, int, tuple[Hashable | None, Hashable]]] = [(0.0, counter, start_state)]
    previous_state: dict[tuple[Hashable | None, Hashable], tuple[Hashable | None, Hashable]] = {}
    node_score: dict[tuple[Hashable | None, Hashable], float] = {start_state: 0.0}
    closed_states: set[tuple[Hashable | None, Hashable]] = set()

    while open_heap:
        _, _, current_state = heapq.heappop(open_heap)

        if current_state in closed_states:
            continue

        previous_node_id, current_node_id = current_state

        if current_node_id == target_node_id:
            path = []
            state_cursor: tuple[Hashable | None, Hashable] | None = current_state
            while state_cursor is not None:
                path.append(state_cursor[1])
                state_cursor = previous_state.get(state_cursor)
            path.reverse()
            return path, node_score[current_state]

        closed_states.add(current_state)

        for neighbor_node_id in graph.successors(current_node_id):
            if previous_node_id is not None and (previous_node_id, current_node_id, neighbor_node_id) in forbidden:
                continue

            next_state: tuple[Hashable | None, Hashable] = (current_node_id, neighbor_node_id)
            if next_state in closed_states:
                continue

            step_cost = _min_edge_weight(
                graph,
                current_node_id,
                neighbor_node_id,
                weight = weight,
                oneway_penalty = oneway_penalty
            )
            if step_cost is None or step_cost < 0:
                continue

            new_score = node_score[current_state] + step_cost
            if new_score < node_score.get(next_state, float("inf")):
                previous_state[next_state] = current_state
                node_score[next_state] = new_score
                counter += 1
                heapq.heappush(
                    open_heap,
                    (new_score + _heuristic(graph, neighbor_node_id, target_node_id), counter, next_state)
                )

    raise PathNotFoundError(f"Path from {source_node_id} to {target_node_id} not found.")

def astar_with_reverse_fallback(
    graph: Any,
    source_node_id: Hashable,
    target_node_id: Hashable,
    weight: str = "length",
    oneway_penalty: float = float("inf"),
    fallback_oneway_penalty: float = 10.0,
    waypoints: list[Hashable] | None = None,
    forbidden_turns: set[tuple[Hashable, Hashable, Hashable]] | None = None
) -> tuple[list[Hashable], float]:
    graph_forbidden_turns = getattr(graph, "graph", {}).get("forbidden_turns", set())
    forbidden_turns = set(forbidden_turns or ()) | set(graph_forbidden_turns or ())
    
    try:
        return astar(
            graph = graph,
            source_node_id = source_node_id,
            target_node_id = target_node_id,
            weight = weight,
            oneway_penalty = oneway_penalty,
            waypoints = waypoints,
            forbidden_turns = forbidden_turns
        )
    except PathNotFoundError:
        try:
            oneway_extended_graph = _add_reversed_oneway_edges(graph)
            return astar(
                graph = oneway_extended_graph,
                source_node_id = source_node_id,
                target_node_id = target_node_id,
                weight = weight,
                oneway_penalty = fallback_oneway_penalty,
                waypoints = waypoints,
                forbidden_turns = forbidden_turns
            )
        except PathNotFoundError:
            fully_extended_graph = _add_all_reversed_edges(graph)
            return astar(
                graph = fully_extended_graph,
                source_node_id = source_node_id,
                target_node_id = target_node_id,
                weight = weight,
                oneway_penalty = fallback_oneway_penalty,
                waypoints = waypoints,
                forbidden_turns = forbidden_turns
            )

def astar(
    graph: Any,
    source_node_id: Hashable,
    target_node_id: Hashable,
    weight: str = "length",
    oneway_penalty: float = float("inf"),
    waypoints: list[Hashable] | None = None,
    forbidden_turns: set[tuple[Hashable, Hashable, Hashable]] | None = None
) -> tuple[list[Hashable], float]:
    graph_forbidden_turns = getattr(graph, "graph", {}).get("forbidden_turns", set())
    forbidden_turns = set(forbidden_turns or ()) | set(graph_forbidden_turns or ())
    
    stops = [source_node_id, *(waypoints or []), target_node_id]
    full_path: list[Hashable] = []
    total_weight = 0.0
    
    for idx in range(len(stops) - 1):
        leg_path, leg_weight = _astar_single_leg(
            graph = graph,
            source_node_id = stops[idx],
            target_node_id = stops[idx + 1],
            weight = weight,
            oneway_penalty = oneway_penalty,
            forbidden_turns = forbidden_turns
        )
        if idx > 0 and leg_path:
            full_path.extend(leg_path[1:])
        else:
            full_path.extend(leg_path)
        total_weight += leg_weight

    return full_path, total_weight