import pytest
import networkx as nx

from src import route_stats

def _build_loop_graph() -> nx.MultiDiGraph:
    graph = nx.MultiDiGraph()
    nodes: dict[int, tuple[float, float, float]] = {
        "node1": (12.034, 56.078, 10.0),
        "node2": (12.035, 56.078, 15.0),
        "node3": (12.036, 56.079, 12.0),
        "node4": (12.037, 56.079, 20.0),
        "node5": (12.037, 56.08, 14.0),
    }

    for node_id, (lat, lon, elevation) in nodes.items():
        graph.add_node(node_id, y = lat, x = lon, elevation = elevation)

    graph.add_edge(
        "node1",
        "node2",
        key = "edge1",
        length = 200.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 100.0
    )
    graph.add_edge(
        "node2",
        "node3",
        key = "edge2",
        length = 300.0,
        surface = "concrete",
        highway = "primary",
        city_bike = 200.0
    )
    graph.add_edge(
        "node2",
        "node1",
        key = "edge3",
        length = 400.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 300.0
    )
    graph.add_edge(
        "node3",
        "node2",
        key = "edge4",
        length = 400.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 300.0
    )
    graph.add_edge(
        "node3",
        "node4",
        key = "edge5",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 300.0
    )
    graph.add_edge(
        "node4",
        "node5",
        key = "edge6",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 100.0
    )
    graph.add_edge(
        "node5",
        "node1",
        key = "edge7",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary",
        city_bike = 100.0
    )

    return graph

def test_compute_route_stats_empty_path():
    graph = _build_loop_graph()

    stats = route_stats.compute_route_stats(graph, [])

    assert stats["total_distance_m"] == 0.0
    assert stats["total_weight"] == 0.0
    assert stats["total_ascent_m"] == 0.0
    assert stats["total_descent_m"] == 0.0
    assert not stats["total_surface_distance_m"]
    assert not stats["surface_percentage"]

def test_compute_route_stats_single_node_path() -> None:
    graph = _build_loop_graph()
    
    stats = route_stats.compute_route_stats(graph, ["node1"])

    assert stats["total_distance_m"] == 0.0
    assert stats["total_weight"] == 0.0
    assert stats["total_ascent_m"] == 0.0
    assert stats["total_descent_m"] == 0.0
    assert not stats["total_surface_distance_m"]
    assert not stats["surface_percentage"]

def test_compute_route_stats_path_outside_graph() -> None:
    graph = _build_loop_graph()

    with pytest.raises(route_stats.RouteStatsError):
        stats = route_stats.compute_route_stats(graph, ["outside_node1", "outside_node2"])

def test_compute_route_stats_correct_output() -> None:
    graph = _build_loop_graph()

    stats = route_stats.compute_route_stats(graph, ["node1", "node2", "node3", "node2"], weight = "city_bike")

    assert stats["total_distance_m"] == pytest.approx(900.0)
    assert stats["total_weight"] == pytest.approx(600.0)
    assert stats["total_ascent_m"] == pytest.approx(8.0)
    assert stats["total_descent_m"] == pytest.approx(3.0)
    assert stats["total_surface_distance_m"]["asphalt"] == pytest.approx(600.0)
    assert stats["total_surface_distance_m"]["concrete"] == pytest.approx(300.0)
    assert set(stats["total_surface_distance_m"].keys()) == {"concrete", "asphalt"}
    assert stats["surface_percentage"]["asphalt"] == pytest.approx(66.66666)
    assert stats["surface_percentage"]["concrete"] == pytest.approx(33.33333)
    assert set(stats["surface_percentage"].keys()) == {"concrete", "asphalt"}

def test_compute_route_stats_in_multidigraph_with_missing_attributes() -> None:
    graph = nx.MultiDiGraph()
    graph.add_node("node1")
    graph.add_node("node2")
    graph.add_node("node3")

    graph.add_edge("node1", "node2", key = 0, length = 200.0, elevation_gain = 12.0)
    graph.add_edge("node2", "node3", key = 0, length = 200.0, elevation_gain = -5.0)

    stats = route_stats.compute_route_stats(graph, ["node1", "node2", "node3"])

    assert stats["total_distance_m"] == pytest.approx(400.0)
    assert stats["total_ascent_m"] == pytest.approx(12.0)
    assert stats["total_descent_m"] == pytest.approx(5.0)
    assert stats["total_surface_distance_m"]["unknown"] == pytest.approx(400.0)
    assert set(stats["total_surface_distance_m"]) == {"unknown"}
    assert stats["surface_percentage"]["unknown"] == pytest.approx(100.0)
    assert set(stats["surface_percentage"].keys()) == {"unknown"}