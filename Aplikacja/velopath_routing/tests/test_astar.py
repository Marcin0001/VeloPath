import pytest
import math
import networkx as nx
from typing import Hashable
import osmnx as ox
from pathlib import Path

from src import astar, gps_snapping, graph_loader

def _build_example_graph() -> nx.MultiDiGraph:
    graph = nx.MultiDiGraph()
    nodes: dict[Hashable, tuple[float, float]] = {
        "node1": (12.034, 56.078),
        "node2": (12.035, 56.078),
        "node3": (12.036, 56.079),
        "node4": (12.035, 56.079),
        "node5": (12.036, 56.078),
        "node6": (12.036, 56.077),
        "node7": (12.036, 56.076)
    }

    for node_id, (lat, lon) in nodes.items():
        graph.add_node(node_id, y = lat, x = lon)

    idx = 0
    edges: list[tuple[Hashable, Hashable, float]] = [
        ("node1", "node2", 300.0),
        ("node2", "node3", 300.0),
        ("node3", "node4", 300.0),
        ("node2", "node5", 300.0),
        ("node4", "node5", 300.0),
        ("node5", "node6", 300.0),
        ("node6", "node7", 300.0)
    ]
    for u, v, length in edges:
        graph.add_edge(
            u,
            v,
            key = f"edge{idx}",
            length = length
        )
        idx += 1
    return graph

def test_haversine_distance_value():
    distance_m = astar.haversine_distance_m(0.0, 0.0, 0.0, 1.0)
    assert math.isclose(distance_m, 111194.93, rel_tol = 1e-3)

def test_haversine_distance_same_point():
    distance_m = astar.haversine_distance_m(12.34, 56.78, 12.34, 56.78)
    assert distance_m == 0.0

def test_haversine_distance_symmetry():
    distance_m_1 = astar.haversine_distance_m(12.34, 56.78, 33.33, 33.33)
    distance_m_2 = astar.haversine_distance_m(33.33, 33.33, 12.34, 56.78)
    assert math.isclose(distance_m_1, distance_m_2, rel_tol = 1e-12)

def test_heuristic_use_node_coordinates():
    graph = nx.DiGraph()
    graph.add_node("A", x = 0.0, y = 0.0)
    graph.add_node("B", x = 1.0, y = 0.0)
    heuristic_result = astar._heuristic(graph, "A", "B")
    assert math.isclose(heuristic_result, 111194.93, rel_tol = 1e-3)

def test_astar_same_source_and_target():
    graph = nx.MultiDiGraph()
    graph.add_node("A", x = 56.78, y = 12.34)
    path, cost = astar.astar(graph, "A", "A")
    assert path == ["A"]
    assert cost == 0.0

def test_astar_shortest_path_and_parallel_edges():
    graph = nx.MultiDiGraph()
    graph.add_node("A", x = 10.0, y = 10.0)
    graph.add_node("B", x = 10.1, y = 10.1)
    graph.add_node("C", x = 10.2, y = 10.2)

    graph.add_edge("A", "B", length = 20000.0)
    graph.add_edge("A", "B", length = 10000.0)
    graph.add_edge("B", "C", length = 30000.0)
    graph.add_edge("A", "C", length = 50000.0)

    path, cost = astar.astar(graph, "A", "C")
    assert path == ["A", "B", "C"]
    assert cost == 40000.0

def test_astar_missing_weight_using_default():
    graph = nx.DiGraph()
    graph.add_node("A", x = 10.0, y = 10.0)
    graph.add_node("B", x = 10.1, y = 10.1)

    graph.add_edge("A", "B")

    path, cost = astar.astar(graph, "A", "B")
    assert path == ["A", "B"]
    assert cost == 1.0

def test_astar_ignore_negative_weight():
    graph = nx.DiGraph()
    graph.add_node("A", x = 10.0, y = 10.0)
    graph.add_node("B", x = 10.1, y = 10.1)

    graph.add_edge("A", "B", length = -10.0)

    with pytest.raises(astar.PathNotFoundError):
        astar.astar(graph, "A", "B")

def test_astar_no_path_or_missing_node():
    graph = nx.MultiDiGraph()
    graph.add_node("A", x = 10.0, y = 10.0)
    graph.add_node("B", x = 10.1, y = 10.1)

    with pytest.raises(astar.PathNotFoundError):
        astar.astar(graph, "A", "B")

    with pytest.raises(astar.PathNotFoundError):
        astar.astar(graph, "A", "C")

@pytest.mark.parametrize(
    ("edge_data", "base_weight", "expected"),
    [
        ({"surface": " asPhaLt  "}, 100.0, 100.0),
        ({"surface": ["  pAvEd", "^$@#&%85782"]}, 100.0, 100.0),
        ({"surface": [" ConCRete  "]}, 100.0, 105.0),
        ({"surface": "gravel"}, 100.0, 140.0),
        ({"surface": "unpaved"}, 100.0, 150.0),
        ({"surface": "dirt"}, 100.0, 160.0),
        ({"surface": "wrong"}, 100.0, 120.0),
        ({"surface": None}, 100.0, 110.0),
    ]
)
def test_astar_single_edge_cost_osm_tags(edge_data, base_weight, expected) -> None:
    attributes = {"length": base_weight, "surface": edge_data["surface"]}
    assert astar._single_edge_cost(
        attributes = attributes,
        weight = "osm_tags"
    ) == pytest.approx(expected)

def test_min_edge_weight_multiedge_osm_tags() -> None:
    graph = nx.MultiDiGraph()
    graph.add_node("Node1", x = 30.0, y = 30.0)
    graph.add_node("Node2", x = 30.001, y = 30.0)
    graph.add_edge("Node1", "Node2", key = 0, length = 300.0, surface="dirt")
    graph.add_edge("Node1", "Node2", key = 1, length = 300.0, surface="concrete")

    assert astar._min_edge_weight(graph, "Node1", "Node2", weight = "osm_tags") == pytest.approx(315.0)

def test_astar_surface_cost_preference() -> None:
    graph = nx.MultiDiGraph()
    graph.add_node("Node1", x = 30.0, y = 30.0)
    graph.add_node("Node2", x = 30.001, y = 30.0)
    graph.add_node("Node3", x = 30.001, y = 30.001)

    graph.add_edge("Node1", "Node2", length = 100.0, surface = "dirt")
    graph.add_edge("Node2", "Node3", length = 100.0, surface = "dirt")
    graph.add_edge("Node1", "Node3", length = 300.0, surface = "concrete")

    path, cost = astar.astar(graph, "Node1", "Node3", weight = "osm_tags")

    assert path == ["Node1", "Node3"]
    assert cost == pytest.approx(315.00)

def test_astar_with_reverse_fallback_and_compare_with_normal():
    graph = nx.MultiDiGraph()
    graph.add_node("node1", x = 30.0, y = 30.0)
    graph.add_node("node2", x = 30.001, y = 30.0)
    graph.add_node("node3", x = 30.001, y = 30.001)

    graph.add_edge("node1", "node2", length = 100.0, surface = "dirt", oneway = "yes")
    graph.add_edge("node2", "node3", length = 100.0, surface = "dirt", oneway = True)

    path, cost = astar.astar_with_reverse_fallback(graph, "node3", "node1", weight = "osm_tags")

    assert path == ["node3", "node2", "node1"]
    assert cost == pytest.approx(3200.00)

    with pytest.raises(astar.PathNotFoundError):
        path, cost = astar.astar(graph, "node3", "node1", weight = "osm_tags")

def test_astar_forbidden_turn_detour() -> None:
    graph = _build_example_graph()

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node5",
        weight = "length"
    )
    
    assert path == ["node1", "node2", "node5"]
    assert weight == pytest.approx(600)

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node5",
        weight = "length",
        forbidden_turns = {("node1", "node2", "node5")}
    )

    assert path == ["node1", "node2", "node3", "node4", "node5"]
    assert weight == pytest.approx(1200)

def test_astar_forbidden_turn_blockade_with_mixed_forbidden_turns() -> None:
    graph = _build_example_graph()
    graph.graph["forbidden_turns"] = {
        ("node1", "node2", "node5"),
    }

    with pytest.raises(astar.PathNotFoundError):
        path, weight = astar.astar(
            graph = graph,
            source_node_id = "node1",
            target_node_id = "node5",
            weight = "length",
            forbidden_turns = [("node2", "node3", "node4")]
        )

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node3",
        weight = "length",
        forbidden_turns = [("node2", "node3", "node4")]
    )
    assert path == ["node1", "node2", "node3"]
    assert weight == pytest.approx(600)

def test_astar_forbidden_turn_depend_on_entry() -> None:
    graph = _build_example_graph()
    graph.graph["forbidden_turns"] = {
        ("node2", "node5", "node6"),
    }

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node2",
        target_node_id = "node6",
        weight = "length"
    )
    assert path == ["node2", "node3", "node4", "node5", "node6"]
    assert weight == pytest.approx(1200)

def test_waypoints_visited_in_order() -> None:
    graph = _build_example_graph()
    graph.add_edge("node4", "node2", key = "new_edge1", length = 800.0)
    graph.add_edge("node4", "node3", key = "new_edge2", length = 200.0)
    graph.add_edge("node3", "node2", key = "new_edge3", length = 200.0)

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node6",
        weight = "length",
        waypoints = ["node4", "node2"]
    )

    assert path == ["node1", "node2", "node3", "node4", "node3", "node2", "node5", "node6"]
    assert weight == pytest.approx(1900)

def test_waypoints_with_unreachable_points() -> None:
    graph = _build_example_graph()
    with pytest.raises(astar.PathNotFoundError):
        path, weight = astar.astar(
            graph = graph,
            source_node_id = "node1",
            target_node_id = "node6",
            weight = "length",
            waypoints = ["node4", "node2"]
        )

    path, weight = astar.astar_with_reverse_fallback(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node6",
        weight = "length",
        waypoints = ["node4", "node2"]
    )

    assert path == ["node1", "node2", "node3", "node4", "node5", "node2", "node5", "node6"]
    assert weight == pytest.approx(2100)

def test_waypoints_with_same_source_and_target_node() -> None:
    graph = _build_example_graph()
    graph.add_edge("node4", "node2", key = "new_edge1", length = 800.0)
    graph.add_edge("node4", "node3", key = "new_edge2", length = 200.0)
    graph.add_edge("node3", "node2", key = "new_edge3", length = 200.0)
    graph.add_edge("node2", "node1", key = "new_edge4", length = 500.0)

    path, weight = astar.astar_with_reverse_fallback(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node1",
        weight = "length"
    )

    assert path == ["node1"]
    assert weight == 0

    path, weight = astar.astar_with_reverse_fallback(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node1",
        weight = "length",
        waypoints = ["node4"]
    )

    assert path == ["node1", "node2", "node3", "node4", "node3", "node2", "node1"]
    assert weight == pytest.approx(1800)

def test_waypoints_isolated_point() -> None:
    graph = _build_example_graph()
    graph.add_node("new_node", x = 12.036, y = 56.074)

    with pytest.raises(astar.PathNotFoundError):
        path, weight = astar.astar_with_reverse_fallback(
            graph = graph,
            source_node_id = "node1",
            target_node_id = "node3",
            weight = "length",
            waypoints = ["new_node"]
        )

@pytest.mark.integration
def test_astar_real_example() -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / "graph_sample_2_0_km.graphml")
    graph = graph_loader.clean_osm_graph(graph)

    source_node_id = gps_snapping.snap_gps_to_nearest_node(
        graph = graph,
        lat = 50.294964,
        lon = 18.953571
    )

    target_node_id = gps_snapping.snap_gps_to_nearest_node(
        graph = graph,
        lat = 50.299481,
        lon = 18.955018
    )

    path, weight = astar.astar_with_reverse_fallback(
        graph = graph,
        source_node_id = source_node_id,
        target_node_id = target_node_id,
    )

    assert len(path) > 0
    assert path[0] == source_node_id
    assert path[-1] == target_node_id
    assert weight == pytest.approx(600, 1e-1)

def test_remove_unnatural_turns_drops() -> None:
    graph = _build_example_graph()
    graph.add_edge("node6", "node5")
    path = ["node1", "node2", "node3", "node4", "node5", "node6", "node5"]

    cleaned_path = astar._remove_unnatural_turns(
        graph = graph,
        path = path,
        distance_function = astar.haversine_distance_m
    )

    assert cleaned_path == ["node1", "node2", "node3", "node4", "node5"]

def test_simplify_collinear_nodes_removing_node() -> None:
    graph = _build_example_graph()
    graph.add_edge("node5", "node7")
    path = ["node1", "node2", "node3", "node4", "node5", "node6", "node7"]

    simplified_path = astar.simplify_collinear_nodes(
        graph = graph,
        path = path,
        max_deviation_deg = 5.0
    )

    assert simplified_path == ["node1", "node2", "node3", "node4", "node5", "node7"]

def test_astar_smooth_geometry_and_weight_recomputing() -> None:
    graph = _build_example_graph()
    graph.add_edge("node5", "node7", length = 600.0)

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node7",
        weight = "length",
        waypoints = ["node6"],
        smooth_geometry = False
    )
    smoothed_path, smoothed_weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node7",
        weight = "length",
        waypoints = ["node6"],
        smooth_geometry = True
    )

    assert path == ["node1", "node2", "node5", "node6", "node7"]
    assert weight == 1200.0
    assert smoothed_path == ["node1", "node2", "node5", "node7"]
    assert smoothed_weight == 1200.0

def test_astar_different_bike_profiles_select_different_routes() -> None:
    graph = nx.MultiDiGraph()
    graph.add_node("node1", x = 12.034, y = 56.78)
    graph.add_node("node2", x = 12.035, y = 56.78)
    graph.add_node("node3", x = 12.036, y = 56.78)

    graph.add_edge(
        "node1",
        "node2",
        key = "edge1",
        length = 150.0,
        highway = "cycleway",
        surface = "asphalt",
        grade = 0.0
    )
    graph.add_edge(
        "node2",
        "node3",
        key = "edge2",
        length = 150.0,
        highway = "cycleway",
        surface = "asphalt",
        grade = 0.0
    )
    graph.add_edge(
        "node1",
        "node3",
        key = "edge3",
        length = 200.0,
        highway = "cycleway",
        surface = "dirt",
        grade = 0.0
    )

    city_bike_path, city_bike_weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node3",
        weight = "city_bike",
    )
    mountain_bike_path, mountain_bike_weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node3",
        weight = "mountain_bike"
    )

    assert city_bike_path == ["node1", "node2", "node3"]
    assert mountain_bike_path == ["node1", "node3"]
    assert city_bike_weight > 0.0
    assert mountain_bike_weight > 0.0

def test_astar_edge_weight_modification() -> None:
    graph = nx.MultiDiGraph()
    graph.add_node("node1", x = 12.034, y = 56.78)
    graph.add_node("node2", x = 12.035, y = 56.78)
    graph.add_node("node3", x = 12.036, y = 56.78)

    graph.add_edge(
        "node1",
        "node2",
        key = "edge1",
        length = 300.0,
        custom_weight = 300.0
    )
    graph.add_edge(
        "node2",
        "node3",
        key = "edge2",
        length = 300.0,
        custom_weight = 300.0
        )
    graph.add_edge(
        "node1",
        "node3",
        key = "edge3",
        length = 300.0,
        custom_weight = 100.0
    )

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node3",
        weight = "custom_weight"
    )
    assert path == ["node1", "node3"]
    assert weight == pytest.approx(100.0)

    graph["node1"]["node3"]["edge3"]["custom_weight"] = 700.0

    path, weight = astar.astar(
        graph = graph,
        source_node_id = "node1",
        target_node_id = "node3",
        weight = "custom_weight"
    )
    assert path == ["node1", "node2", "node3"]
    assert weight == pytest.approx(600.0)