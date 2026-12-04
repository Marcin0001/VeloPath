import heapq
import math
from typing import Any, Hashable, Callable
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

def _bearing_angle_deg(
    lat1: float,
    lon1: float,
    lat2: float,
    lon2: float
) -> float:
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    phi_delta_lon = math.radians(lon2 - lon1)
    y = math.sin(phi_delta_lon) * math.cos(phi2)
    x = math.cos(phi1) * math.sin(phi2) - math.sin(phi1) * math.cos(phi2) * math.cos(phi_delta_lon)
    return (math.degrees(math.atan2(y, x)) + 360.0) % 360.0

def _angle_diff_deg(angle1: float, angle2: float):
    diff = abs(angle1 - angle2) % 360
    return 360.0 - diff if diff > 180.0 else diff

def _remove_unnatural_turns(
    graph: Any,
    path: list[Hashable],
    min_turn_angle_deg: float = 150.0,
    max_part_len_m: float = 150.0,
    distance_function: Callable[[float, float, float, float], float] | None = None,
    reconnect_function: Callable[[Any, Hashable, Hashable], list[Hashable] | None] | None = None
) -> list[Hashable]:
    if len(path) < 3:
        return list(path)

    cleaned_path: list[Hashable] = [path[0]]
    for node in path[1:]:
        cleaned_path.append(node)

        while len(cleaned_path) >= 3 and cleaned_path[-1] == cleaned_path[-3]:
            cleaned_path.pop()
            cleaned_path.pop()

        while len(cleaned_path) >= 3:
            u, v, w = cleaned_path[-3], cleaned_path[-2], cleaned_path[-1]
            node_u, node_v, node_w = graph.nodes[u], graph.nodes[v], graph.nodes[w]

            part1 = distance_function(node_u["y"], node_u["x"], node_v["y"], node_v["x"]) if distance_function else 0.0
            part2 = distance_function(node_v["y"], node_v["x"], node_w["y"], node_w["x"]) if distance_function else 0.0
            if distance_function and (part1 > max_part_len_m or part2 > max_part_len_m):
                break

            bearing_angle1_deg = _bearing_angle_deg(node_u["y"], node_u["x"], node_v["y"], node_v["x"])
            bearing_angle2_deg = _bearing_angle_deg(node_v["y"], node_v["x"], node_w["y"], node_w["x"])
            turn_angle = _angle_diff_deg(bearing_angle1_deg, bearing_angle2_deg)

            if turn_angle < min_turn_angle_deg:
                break

            if graph.has_edge(u, w):
                cleaned_path.pop(-2)
            elif reconnect_function is not None:
                bridge = reconnect_function(graph, u, w)
                if bridge and len(bridge) >= 2 and bridge[-1] == w:
                    cleaned_path[-3:] = bridge
                else:
                    break
            else:
                break
    
    return cleaned_path

def simplify_collinear_nodes(
    graph: Any,
    path: list[Hashable],
    max_deviation_deg: float = 8.0
) -> list[Hashable]:
    if len(path) < 3:
        return list(path)

    result_path: list[Hashable] = [path[0]]
    for idx in range(1, len(path) - 1):
        prev_id = result_path[-1]
        curr_id = path[idx]
        next_id = path[idx + 1]

        if not graph.has_edge(prev_id, next_id):
            result_path.append(curr_id)
            continue

        node_prev = graph.nodes[prev_id]
        node_curr = graph.nodes[curr_id]
        node_next = graph.nodes[next_id]

        bearing_angle1_deg = _bearing_angle_deg(node_prev["y"], node_prev["x"], node_curr["y"], node_curr["x"])
        bearing_angle2_deg = _bearing_angle_deg(node_curr["y"], node_curr["x"], node_next["y"], node_next["x"])

        if _angle_diff_deg(bearing_angle1_deg, bearing_angle2_deg) > max_deviation_deg:
            result_path.append(curr_id)

    result_path.append(path[-1])
    return result_path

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

def _recompute_path_weight(
    graph: Any,
    path: list[Hashable],
    weight: str = "length",
    oneway_penalty: float = float("inf")
) -> float:
    total_weight = 0.0
    for u_node_id, v_node_id in zip(path, path[1:]):
        step_weight = _min_edge_weight(
            graph = graph,
            u_node_id = u_node_id,
            v_node_id = v_node_id,
            weight = weight,
            oneway_penalty = oneway_penalty
        )

        if step_weight is not None and step_weight >= 0:
            total_weight += step_weight
    return total_weight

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
    forbidden_turns: set[tuple[Hashable, Hashable, Hashable]] | None = None,
    smooth_geometry: bool = False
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
            forbidden_turns = forbidden_turns,
            smooth_geometry = smooth_geometry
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
                forbidden_turns = forbidden_turns,
                smooth_geometry = smooth_geometry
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
                forbidden_turns = forbidden_turns,
                smooth_geometry = smooth_geometry
            )

def astar(
    graph: Any,
    source_node_id: Hashable,
    target_node_id: Hashable,
    weight: str = "length",
    oneway_penalty: float = float("inf"),
    waypoints: list[Hashable] | None = None,
    forbidden_turns: set[tuple[Hashable, Hashable, Hashable]] | None = None,
    smooth_geometry: bool = False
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

    if smooth_geometry and len(full_path) >= 3:
        smoothed_part = _remove_unnatural_turns(
            graph = graph,
            path = full_path,
            distance_function = haversine_distance_m
        )
        smoothed_part = simplify_collinear_nodes(
            graph = graph,
            path = smoothed_part
        )

        if smoothed_part != full_path:
            full_path = smoothed_part
            total_weight = _recompute_path_weight(
                graph = graph,
                path = full_path,
                weight = weight,
                oneway_penalty = oneway_penalty
            )

    return full_path, total_weight