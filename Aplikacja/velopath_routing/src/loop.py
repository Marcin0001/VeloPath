import math
from typing import Hashable, Any
from src.astar import PathNotFoundError, astar, haversine_distance_m
from dataclasses import dataclass

class LoopNotFoundError(PathNotFoundError):
    """Loop generation error"""

@dataclass
class LoopVariant:
    waypoints: list[Hashable]
    path: list[Hashable]
    total_distance_m: float
    distance_diff_m: float
    score_m: float

def _direction_angle_deg(
    start_x: float,
    start_y: float,
    target_x: float,
    target_y: float
) -> float:
    delta_x = target_x - start_x
    delta_y = target_y - start_y
    return (math.degrees(math.atan2(delta_y, delta_x)) + 360.0) % 360.0

def _chain_cost(
    graph: Any,
    nodes: list[Hashable],
    weight: str = "length"
) -> tuple[float, list[Hashable]]:
    total_cost = 0.0
    full_path: list[Hashable] = []

    for i in range(len(nodes) - 1):
        part_path, part_cost = astar(graph, nodes[i], nodes[i + 1], weight = weight)
        total_cost += part_cost
        if i == 0:
            full_path.extend(part_path)
        else:
            full_path.extend(part_path[1:])

    return total_cost, full_path

def _fallback_loop_variant(
    graph: Any,
    start_node_id: Hashable,
    start_x: float,
    start_y: float,
    target_distance_m: float,
    expected_part_len_m: float,
    n_waypoints: int,
    weight: str,
) -> LoopVariant:
    if start_node_id not in graph:
            raise LoopNotFoundError("Start node doesn't exist in given graph.")
    if n_waypoints not in (1, 2, 3, 4, 5):
        raise ValueError("Number of waypoints must be an integer in range 1-5")
    if (
        start_x <= -180.0
        or start_x >= 180.0
        or start_y <= -90.0
        or start_y >= 90.0
        or not math.isfinite(start_x)
        or not math.isfinite(start_y)
        or math.isnan(start_x)
        or math.isnan(start_y)
    ):
        raise ValueError("Start node coordinates are incorrect")

    candidates: list[tuple[float, float, Hashable]] = []
    for node_id, node in graph.nodes(data = True):
        if node_id == start_node_id or "x" not in node or "y" not in node:
            continue

        x = float(node["x"])
        y = float(node["y"])
        if (
            x <= -180.0
            or x >= 180.0
            or y <= -90.0
            or y >= 90.0
            or not math.isfinite(x)
            or not math.isfinite(y)
            or math.isnan(x)
            or math.isnan(y)
        ):
            continue
    
        if target_distance_m <= 0:
            raise ValueError("Target distance is incorrect")

        approx_distance_m = haversine_distance_m(start_y, start_x, y, x)
        candidates.append((abs(approx_distance_m - expected_part_len_m), approx_distance_m, node_id))

    candidates.sort(key = lambda item: (item[0], item[1]))
    fallback_waypoints = [node_id for _,_, node_id in candidates[:n_waypoints]]
    if len(fallback_waypoints) < n_waypoints:
        raise LoopNotFoundError(f"Loop from {start_node_id} containing {n_waypoints} waypoints not found.")

    try:
        total_cost_m, full_path = _chain_cost(
            graph = graph,
            nodes = [start_node_id, *fallback_waypoints, start_node_id],
            weight = weight
        )
    except PathNotFoundError as ex:
        raise LoopNotFoundError(f"Loop from {start_node_id} containing {n_waypoints} waypoints not found.") from ex

    repeated_nodes = len(full_path) - len(set(full_path)) - 1
    penalty_m = max(0, repeated_nodes) * (0.1 * target_distance_m)
    distance_diff_m = abs(total_cost_m - target_distance_m)

    return LoopVariant(
        waypoints = fallback_waypoints,
        path = full_path,
        total_distance_m = total_cost_m,
        distance_diff_m = distance_diff_m,
        score_m = distance_diff_m + penalty_m
    )

def _collect_loop_variants(
    graph: Any,
    start_node_id: Hashable,
    target_distance_m: float,
    n_waypoints: int = 3,
    weight: str = "length",
    min_ratio: float = 0.1,
    max_ratio: float = 0.5,
    max_nodes_per_sector: int = 5,
    acceptable_error: float = 0.25,
    road_factor: float = 1.4,
    max_variants: int = 1,
    enable_fallback: bool = True
) -> list[LoopVariant]:
    if start_node_id not in graph:
        raise LoopNotFoundError("Start node doesn't exist in given graph.")
    if n_waypoints not in (1, 2, 3, 4, 5):
        raise ValueError("Number of waypoints must be an integer in range 1-5")
    if acceptable_error <= 0:
        raise ValueError("Acceptable error must be higher than 0.")
    if road_factor <= 0:
        raise ValueError("Road factor must be higher than 0.")
    if max_variants <= 0:
        raise ValueError("Max variants must be higher than 0.")

    start_node = graph.nodes[start_node_id]
    start_x = float(start_node["x"])
    start_y = float(start_node["y"])

    if (
        start_x <= -180.0
        or start_x >= 180.0
        or start_y <= -90.0
        or start_y >= 90.0
        or not math.isfinite(start_x)
        or not math.isfinite(start_y)
        or math.isnan(start_x)
        or math.isnan(start_y)
    ):
        raise ValueError("Start node coordinates are incorrect")

    if target_distance_m <= 0:
        raise ValueError("Target distance is incorrect")
    if min_ratio <= 0 or max_ratio <= 0 or min_ratio > max_ratio:
        raise ValueError("Radius ratios are incorrect")
    if max_nodes_per_sector <= 0:
        raise ValueError("Max nodes per sector must be a positive number")

    expected_part_len_m = (target_distance_m / (2.0 * n_waypoints)) / road_factor
    acceptable_error_m = acceptable_error * target_distance_m

    sectors_angle_width = 360.0 / n_waypoints
    scale_factors = (0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 8.0)
    angle_offsets_deg = (0.0, 180.0 / n_waypoints)

    variants_by_key: dict[tuple[Hashable, ...], LoopVariant] = {}

    for scale_factor in scale_factors:
        for angle_offset_deg in angle_offsets_deg:
            current_min_r_m = target_distance_m * min_ratio / (scale_factor * road_factor)
            current_max_r_m = target_distance_m * max_ratio * (scale_factor / road_factor)
            sectors: list[list[tuple[float, Hashable]]] = [[] for _ in range(n_waypoints)]

            for node_id, node in graph.nodes(data = True):
                if node_id == start_node_id or "x" not in node or "y" not in node:
                    continue

                x = float(node["x"])
                y = float(node["y"])

                if (
                    x < -180.0
                    or x > 180.0
                    or y < -90.0
                    or y > 90.0
                    or not math.isfinite(x)
                    or not math.isfinite(y)
                    or math.isnan(x)
                    or math.isnan(y)
                ):
                    continue

                approx_dist_m = haversine_distance_m(start_y, start_x, y, x)
                if not (current_min_r_m <= approx_dist_m and approx_dist_m <= current_max_r_m):
                    continue

                angle_deg = (_direction_angle_deg(start_x, start_y, x, y) - angle_offset_deg) % 360.0
                sector_idx = min(int(angle_deg // sectors_angle_width), n_waypoints - 1)
                score_m = abs(approx_dist_m - expected_part_len_m)

                sectors[sector_idx].append((score_m, node_id))

            cut_sectors: list[list[Hashable]] = []
            has_empty_sector = False
            for sector in sectors:
                sector.sort(key = lambda item: item[0])
                chosen_node_ids = [node_id for _, node_id in sector[:max_nodes_per_sector]]
                if not chosen_node_ids:
                    has_empty_sector = True
                cut_sectors.append(chosen_node_ids)

            if has_empty_sector:
                continue

            combos: list[list[Hashable]] = [[]]
            for sector in cut_sectors:
                combos = [prev + [candidate] for prev in combos for candidate in sector]

            for waypoints in combos:
                if(len(set(waypoints)) != len(waypoints)):
                    continue

                key = tuple(waypoints)
                if key in variants_by_key:
                    continue

                try:
                    total_cost_m, full_path = _chain_cost(
                        graph,
                        [start_node_id, *waypoints, start_node_id],
                        weight = weight
                    )
                except PathNotFoundError:
                    continue

                repeated_nodes = len(full_path) - len(set(full_path)) - 1
                penalty_m = max(0, repeated_nodes) * (0.1 * target_distance_m)
                distance_diff_m = abs(total_cost_m - target_distance_m)
                score_m = distance_diff_m + penalty_m

                variants_by_key[key] = LoopVariant(
                    waypoints = list(waypoints),
                    path = full_path,
                    total_distance_m = total_cost_m,
                    distance_diff_m = distance_diff_m,
                    score_m = score_m
                )

            sorted_variants = sorted(
                variants_by_key.values(),
                key = lambda v: (v.score_m, v.distance_diff_m, v.total_distance_m)
            )
            if len(sorted_variants) >= max_variants and sorted_variants[0].distance_diff_m <= acceptable_error_m:
                return sorted_variants[:max_variants]

    if not variants_by_key:
        if enable_fallback:
            fallback_variant = _fallback_loop_variant(
                graph = graph,
                start_node_id = start_node_id,
                start_x = start_x,
                start_y = start_y,
                target_distance_m = target_distance_m,
                expected_part_len_m = expected_part_len_m,
                n_waypoints = n_waypoints,
                weight = weight
            )
            return [fallback_variant]
        else:
            raise LoopNotFoundError(f"Loop from {start_node_id} containing {n_waypoints} waypoints not found.")

    sorted_variants = sorted_variants = sorted(
        variants_by_key.values(),
        key = lambda v: (v.score_m, v.distance_diff_m, v.total_distance_m)
    )
    return sorted_variants[:max_variants]

def generate_loop_waypoints(
    graph: Any,
    start_node_id: Hashable,
    target_distance_m: float,
    n_waypoints: int = 3,
    weight: str = "length",
    min_ratio: float = 0.1,
    max_ratio: float = 0.5,
    max_nodes_per_sector: int = 5,
    acceptable_error: float = 0.25,
    road_factor: float = 1.4,
    enable_fallback: bool = True
) -> list[Hashable]:
    variants = _collect_loop_variants(
        graph = graph,
        start_node_id = start_node_id,
        target_distance_m = target_distance_m,
        n_waypoints = n_waypoints,
        weight = weight,
        min_ratio = min_ratio,
        max_ratio = max_ratio,
        max_nodes_per_sector = max_nodes_per_sector,
        acceptable_error = acceptable_error,
        road_factor = road_factor,
        max_variants = 1,
        enable_fallback = enable_fallback
    )
    return variants[0].waypoints

def generate_loop_variants(
    graph: Any,
    start_node_id: Hashable,
    target_distance_m: float,
    n_waypoints: int = 3,
    weight: str = "length",
    min_ratio: float = 0.1,
    max_ratio: float = 0.5,
    max_nodes_per_sector: int = 5,
    acceptable_error: float = 0.25,
    road_factor: float = 1.4,
    max_variants: int = 3,
    enable_fallback: bool = True
) -> list[LoopVariant]:
    return _collect_loop_variants(
        graph = graph,
        start_node_id = start_node_id,
        target_distance_m = target_distance_m,
        n_waypoints = n_waypoints,
        weight = weight,
        min_ratio = min_ratio,
        max_ratio = max_ratio,
        max_nodes_per_sector = max_nodes_per_sector,
        acceptable_error = acceptable_error,
        road_factor = road_factor,
        max_variants = max_variants,
        enable_fallback = enable_fallback
    )