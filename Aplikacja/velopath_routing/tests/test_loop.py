import pytest
import networkx as nx
import osmnx as ox
import requests
import time
import psutil
import csv
from pathlib import Path

from src import loop, graph_loader, gps_snapping, astar
from typing import Hashable, Any

API_URL = "http://127.0.0.1:8000/api/route/loop"

class _NodesView(dict):
    def __call__(self, data: bool = False):
        if data:
            return self.items()
        return self.keys()

class FakeGraph:
    def __init__(
        self,
        nodes: dict[str, dict[str, float]],
        edges: dict[tuple[str, str], float]
    ):
        self.nodes = _NodesView(nodes)
        self._edges = edges

    def __contains__(
            self,
            node_id: Hashable
    ) -> bool:
        return node_id in self.nodes

    def successors(
        self,
        node_id: Hashable
    ) -> list[Hashable]:
        return [v for (u, v) in self._edges if u == node_id]

    def get_edge_data(
        self,
        u: Hashable,
        v: Hashable,
        default: Any = None
    ) -> dict[str, float] | Any:
        length = self._edges.get((u, v))
        if length is None:
            return default
        return {"length": length}

APPROX_AVG_LON_DEG_M = 70868
APPROX_AVG_LAT_DEG_M = 111197

@pytest.fixture
def sample_graph() -> FakeGraph:
    nodes = {
        "node1": {"x": 0.0, "y": 0.0},
        "node2": {"x": 0.001, "y": 0.0},
        "node3": {"x": -0.002, "y": 0.002},
        "node4": {"x": 0.003, "y": -0.002},
    }
    edges = {
        ("node1", "node2"): 300.0,
        ("node2", "node3"): 300.0,
        ("node3", "node4"): 300.0,
        ("node4", "node1"): 300.0,
    }
    return FakeGraph(nodes, edges)

def test_generate_loop_waypoints_success(monkeypatch: pytest.MonkeyPatch, sample_graph: FakeGraph) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 300.0
    )

    def fake_astar(
        graph: Any,
        source_node_id: Hashable,
        target_node_id: Hashable,
        weight: str = "length"
    ) -> tuple[list[Hashable], float]:
        cost = graph._edges.get((source_node_id, target_node_id))
        if cost is None:
            raise astar.PathNotFoundError(f"Path from {source_node_id} to {target_node_id} not found.")
        return [source_node_id, target_node_id], cost

    monkeypatch.setattr(
        loop,
        "astar",
        fake_astar
    )

    waypoints = loop.generate_loop_waypoints(
        graph = sample_graph,
        start_node_id = "node1",
        target_distance_m = 1200.0,
        n_waypoints = 3,
        min_ratio = 0.1,
        max_ratio = 0.5,
        max_nodes_per_sector = 2
    )

    assert len(waypoints) == 3
    assert len(set(waypoints)) == 3
    assert "node1" not in waypoints

def test_missing_start_node(sample_graph: FakeGraph) -> None:
    with pytest.raises(loop.LoopNotFoundError):
        loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node0",
            target_distance_m = 1200.0
        )

def test_invalid_n_waypoints(sample_graph: FakeGraph) -> None:
    with pytest.raises(ValueError):
        loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 1200.0,
            n_waypoints = 0
        )

def test_empty_sector(monkeypatch: pytest.MonkeyPatch, sample_graph: FakeGraph) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 30000.0
    )

    with pytest.raises(loop.LoopNotFoundError):
        loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 1200.0,
            n_waypoints = 3,
            enable_fallback = False
        )

def test_penalty_choose_path_without_repeats(monkeypatch: pytest.MonkeyPatch) -> None:
    nodes = {
        "node1": {"x": 0.0, "y": 0.0},
        "node2": {"x": 0.003, "y": 0.0},
        "node3": {"x": 0.0031, "y": 0.0},
        "node4": {"x": -0.003, "y": 0.003},
        "node5": {"x": -0.003, "y": -0.003},
        "node6": {"x": 0.0, "y": 0.003},
        "node7": {"x": 0.003, "y": -0.003}
    }
    graph = FakeGraph(nodes, edges={})

    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 300.0
    )

    def fake_astar(
            graph: Any,
            source_node_id: Hashable,
            target_node_id: Hashable,
            weight: str = "length"
        ) -> tuple[list[Hashable], float]:
        if (source_node_id, target_node_id) == ("node3", "node4"):
            return ["node3", "node6", "node4"], 300.0
        elif (source_node_id, target_node_id) == ("node4", "node5"):
            return ["node4", "node6", "node5"], 300.0
        return [source_node_id, target_node_id], 300.0

    monkeypatch.setattr(
        loop,
        "astar",
        fake_astar
    )

    waypoints = loop.generate_loop_waypoints(
        graph = graph,
        start_node_id = "node1",
        target_distance_m = 1200.0,
        n_waypoints = 3,
        max_nodes_per_sector = 2
    )

    assert waypoints[0] == "node2"

@pytest.mark.parametrize("wrong_x, wrong_y", [
    (float("nan"), 0.0),
    (0.0, float("nan")),
    (float("inf"), 0.0),
    (0.0, float("inf")),
    (float("-inf"), 0.0),
    (0.0, float("-inf")),
    (300.0, 0.0),
    (-300.0, 0.0),
    (0.0, 300.0),
    (0.0, -300.0),
    (-300.0, -300.0),
    (300.0, 300.0),
    (-300.0, 300.0),
    (300.0, -300.0),
    (180.0001, 0.0),
    (180.0001, 90.0001),
    (180.0001, -90.0001),
    (-180.0001, 0.0),
    (-180.0001, 90.0001),
    (-180.0001, -90.0001),
])
def test_generate_loop_waypoints_with_out_of_range_start_and_candidate_coordinates(monkeypatch: pytest.MonkeyPatch, wrong_x: float, wrong_y: float) -> None:
    nodes =  {
        "node1": {"x": wrong_x, "y": wrong_y},
        "node2": {"x": 0.0, "y": 0.0}
    }
    
    graph = FakeGraph(
        nodes = nodes,
        edges = {}
    )

    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 300.0
    )

    monkeypatch.setattr(
        loop,
        "astar",
        lambda graph, source_node_id, target_node_id, weight = "length": ([source_node_id, target_node_id], 300.0)
    )

    with pytest.raises(ValueError):
        loop.generate_loop_waypoints(
            graph = graph,
            start_node_id = "node1",
            target_distance_m = 1200.0,
            n_waypoints = 1,
            max_nodes_per_sector = 1
        )

    with pytest.raises(loop.LoopNotFoundError):
        loop.generate_loop_waypoints(
            graph = graph,
            start_node_id = "node2",
            target_distance_m = 1200.0,
            n_waypoints = 1,
            max_nodes_per_sector = 1
        )

def test_generate_loop_waypoints_with_extreme_coordinates(monkeypatch: pytest.MonkeyPatch) -> None:
    nodes = {
        "node1": {"x": 179.9999, "y": 89.9999},
        "node2": {"x": -179.9999, "y": 89.9999},
        "node3": {"x": -179.9999, "y": -89.9999},
        "node4": {"x": 179.9999, "y": -89.9999},
        "node5": {"x": 179.9999, "y": 89.9999}
    }

    graph = FakeGraph(
        nodes = nodes,
        edges = {}
    )

    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 300.0
    )

    monkeypatch.setattr(
        loop,
        "astar",
        lambda graph, source_node_id, target_node_id, weight = "length": ([source_node_id, target_node_id], 300.0)
    )

    waypoints = loop.generate_loop_waypoints(
        graph = graph,
        start_node_id = "node1",
        target_distance_m = 1200.0,
        n_waypoints = 3,
        max_nodes_per_sector = 2
    )

    assert len(waypoints) == 3

def test_generate_loop_waypoints_no_way_back(monkeypatch: pytest.MonkeyPatch, sample_graph: FakeGraph) -> None:
    del sample_graph._edges[("node4","node1")]
    
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 300.0
    )

    def fake_astar(
        graph: Any,
        source_node_id: Hashable,
        target_node_id: Hashable,
        weight: str = "length"
    ) -> tuple[list[Hashable], float]:
        cost = graph._edges.get((source_node_id, target_node_id))
        if cost is None:
            raise astar.PathNotFoundError(f"Path from {source_node_id} to {target_node_id} not found.")
        return [source_node_id, target_node_id], cost

    monkeypatch.setattr(
        loop,
        "astar",
        fake_astar
    )

    with pytest.raises(loop.LoopNotFoundError):
        waypoints = loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 1200.0,
            n_waypoints = 1,
            min_ratio = 0.1,
            max_ratio = 0.5,
            max_nodes_per_sector = 2
        )

@pytest.mark.parametrize(
        ("graph_sample_name", "target_distance_m", "n_waypoints"),
        [
            ("graph_sample_0_5_km.graphml", 1000, 5),
            ("graph_sample_2_0_km.graphml", 1300, 2)
        ]
)
@pytest.mark.integration
def test_generate_loop_waypoints_real_examples(graph_sample_name: str, target_distance_m: float, n_waypoints: int) -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / graph_sample_name)
    graph = graph_loader.clean_osm_graph(graph)

    source_node_id = gps_snapping.snap_gps_to_nearest_node(
        graph = graph,
        lat = 50.294964,
        lon = 18.953571
    )

    waypoints = loop.generate_loop_waypoints(
        graph = graph,
        start_node_id = source_node_id,
        target_distance_m = target_distance_m,
        n_waypoints = n_waypoints
    )

    assert len(waypoints) == n_waypoints

    path, weight = astar.astar(
        graph = graph,
        source_node_id = source_node_id,
        target_node_id = source_node_id,
        waypoints = waypoints
    )

    for waypoint in waypoints:
        assert waypoint in path

    assert path[0] == path[-1] == source_node_id

def test_generate_loop_waypoints_scaling_radius_on_empty_sector(monkeypatch: pytest.MonkeyPatch, sample_graph: FakeGraph) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda x1, y1, x2, y2: 1000.0
    )

    monkeypatch.setattr(
        loop,
        "astar",
        lambda graph, source_node_id, target_node_id, weight="length": ([source_node_id, target_node_id], 300.0)
    )

    waypoints = loop.generate_loop_waypoints(
        graph = sample_graph,
        start_node_id = "node1",
        target_distance_m = 500.0,
        n_waypoints = 3,
        min_ratio = 0.1,
        max_ratio = 0.5,
        max_nodes_per_sector = 2
    )

    assert len(waypoints) == 3
    assert len(set(waypoints)) == 3
    assert "node1" not in waypoints

def test_generate_loop_waypoints_error_after_exceeding_max_scale(monkeypatch: pytest.MonkeyPatch, sample_graph: FakeGraph) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda x1, y1, x2, y2: 1000000.0
    )

    with pytest.raises(loop.LoopNotFoundError):
        loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 500.0,
            n_waypoints = 3,
            enable_fallback = False
        )

@pytest.mark.parametrize(
    ("n_waypoints", "min_ratio", "max_ratio", "max_nodes_per_sector"),
    [
        (0, 0.1, 0.5, 1),
        (6, 0.2, 0.2, 2),
        (10, 0.3, 0.9, 3),
        (1, 0.5, 0.4, 4),
        (2, 0, 0.5, 0),
        (3, 0, 0, 6),
        (-21, 0.2, 0.3, 7),
        (5, 0.8, 0.9, -5)
    ]
)
def test_generate_loop_waypoints_incorrect_parameters(
    sample_graph: FakeGraph,
    n_waypoints: int,
    min_ratio: float,
    max_ratio: float,
    max_nodes_per_sector: int
) -> None:
    with pytest.raises(ValueError):
        loop.generate_loop_waypoints(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 500.0,
            n_waypoints = n_waypoints,
            min_ratio = min_ratio,
            max_ratio = max_ratio,
            max_nodes_per_sector = max_nodes_per_sector
        )

@pytest.mark.parametrize (
    ("graph_sample_file", "target_distance_m", "n_waypoints", "max_error"),
    [
        ("graph_sample_0_5_km.graphml", 1000.0, 3, 0.25),
        ("graph_sample_0_5_km.graphml", 400.0, 2, 0.25),
        ("graph_sample_0_5_km.graphml", 1500.0, 5, 0.25),
        ("graph_sample_0_5_km.graphml", 500.0, 1, 0.25),
        ("graph_sample_0_5_km.graphml", 1000.0, 4, 0.25),
        ("graph_sample_2_0_km.graphml", 1000.0, 5, 0.25),
        ("graph_sample_2_0_km.graphml", 400.0, 2, 0.25),
        ("graph_sample_2_0_km.graphml", 1500.0, 3, 0.25),
        ("graph_sample_2_0_km.graphml", 500.0, 1, 0.25),
        ("graph_sample_2_0_km.graphml", 1000.0, 3, 0.25),
        ("graph_sample_2_0_km.graphml", 5000.0, 4, 0.25),
        ("graph_sample_2_0_km.graphml", 6000.0, 5, 0.25),
    ]
)
@pytest.mark.integration
def test_generate_loop_waypoints_real_example_within_margins(
    graph_sample_file: str,
    target_distance_m: float,
    n_waypoints: int,
    max_error: float
) -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / graph_sample_file)
    graph = graph_loader.clean_osm_graph(graph)

    source_node_id = gps_snapping.snap_gps_to_nearest_node(
            graph = graph,
            lat = 50.294964,
            lon = 18.953571
    )

    waypoints = loop.generate_loop_waypoints(
        graph = graph,
        start_node_id = source_node_id,
        target_distance_m = target_distance_m,
        n_waypoints = n_waypoints
    )

    _, total_length_m = astar.astar(
        graph = graph,
        source_node_id = source_node_id,
        target_node_id = source_node_id,
        waypoints = waypoints
    )

    assert abs(total_length_m - target_distance_m) <= target_distance_m * max_error

def test_generate_loop_variants_invalid_max_variants(
    sample_graph: FakeGraph
) -> None:
    with pytest.raises(ValueError):
        loop.generate_loop_variants(
            sample_graph,
            start_node_id = "node1",
            target_distance_m = 1000.0,
            max_variants = 0
        )

def test_generate_loop_variants_invalid_road_factor(
    sample_graph: FakeGraph
) -> None:
    with pytest.raises(ValueError):
        loop.generate_loop_variants(
            sample_graph,
            start_node_id = "node1",
            target_distance_m = 1000.0,
            road_factor = 0
        )

def test_generate_loop_variants_returns_sorted_unique_variants(
    monkeypatch: pytest.MonkeyPatch,
    sample_graph: FakeGraph
) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda lat1, lon1, lat2, lon2: 120.0
    )
    monkeypatch.setattr(
        loop,
        "astar",
        lambda 
            graph,
            source_node_id,
            target_node_id,
            weight = "length": ([source_node_id, target_node_id], 300.0)
    )

    variants = loop.generate_loop_variants(
        sample_graph,
        start_node_id = "node1",
        target_distance_m = 1000.0,
        n_waypoints = 3,
        max_nodes_per_sector = 2
    )

    assert len(variants) >= 1
    assert all(isinstance(variant, loop.LoopVariant) for variant in variants)
    assert [variant.score_m for variant in variants] == sorted(variant.score_m for variant in variants)

    waypoints_tuples = [tuple(variant.waypoints) for variant in variants]
    assert len(waypoints_tuples) == len(set(waypoints_tuples))

    single_variant_waypoints = loop.generate_loop_waypoints(
        graph = sample_graph,
        start_node_id = "node1",
        target_distance_m = 1000.0,
        n_waypoints = 3,
        max_nodes_per_sector = 2
    )
    assert single_variant_waypoints == variants[0].waypoints

def test_generate_loop_variants_not_found(
    monkeypatch: pytest.MonkeyPatch,
    sample_graph: FakeGraph
) -> None:
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda lon1, lat1, lon2, lat2: 99999999999.0
    )

    with pytest.raises(loop.LoopNotFoundError):
        loop.generate_loop_variants(
            graph = sample_graph,
            start_node_id = "node1",
            target_distance_m = 1000.0,
            n_waypoints = 3,
            enable_fallback = False
        )

@pytest.mark.parametrize(
        "graph_sample_file",
        [
            "graph_sample_0_5_km.graphml",
            "graph_sample_2_0_km.graphml"
        ]
)
@pytest.mark.integration
def test_generate_loop_variants_real_graph(graph_sample_file: str) -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / graph_sample_file)
    graph = graph_loader.clean_osm_graph(graph)

    source_node_id = gps_snapping.snap_gps_to_nearest_node(
            graph = graph,
            lat = 50.294964,
            lon = 18.953571
    )

    variants = loop.generate_loop_variants(
        graph = graph,
        start_node_id = source_node_id,
        target_distance_m = 800.0,
        n_waypoints = 3,
        max_variants = 3
    )

    assert 1 <= len(variants)
    assert len(variants) <= 3
    for variant in variants:
        assert isinstance(variant, loop.LoopVariant)
        assert len(variant.waypoints) == 3
        assert variant.path[0] == source_node_id
        assert variant.path[-1] == source_node_id
        assert variant.total_distance_m > 0

def test_fallback_loop_variant_picks_nodes_near_expected_distance() -> None:
    start_x = 12.34
    start_y = 56.78
    nodes = {
        "node1": {"x": start_x, "y": start_y},
        "node2": {"x": start_x + 3000.0 / APPROX_AVG_LON_DEG_M, "y": start_y},
        "node3": {"x": start_x, "y": start_y + 4000.0 / APPROX_AVG_LAT_DEG_M},
        "node4": {"x": start_x + 300.0 / APPROX_AVG_LON_DEG_M, "y": start_y},
        "node5": {"x": start_x + 10000.0 / APPROX_AVG_LON_DEG_M, "y": start_y}
    }
    edges = {
        ("node1", "node2"): 3000.0,
        ("node2", "node3"): 3000.0,
        ("node3", "node1"): 3000.0,
        ("node1", "node4"): 300.0,
        ("node4", "node5"): 10000.0,
        ("node5", "node1"): 10000.0
    }
    graph = FakeGraph(
        nodes = nodes,
        edges = edges
    )

    variant = loop._fallback_loop_variant(
        graph = graph,
        start_node_id = "node1",
        start_x = start_x,
        start_y = start_y,
        target_distance_m = 10000.0,
        expected_part_len_m = 3000.0,
        n_waypoints = 2,
        weight = "length"
    )

    assert isinstance(variant, loop.LoopVariant)
    assert variant.waypoints == ["node2", "node3"]
    assert variant.path == ["node1", "node2", "node3", "node1"]
    assert variant.total_distance_m == pytest.approx(9000.0)

def test_generate_loop_waypoints_empty_sector_uses_fallback(
    monkeypatch: pytest.MonkeyPatch,
):
    start_x = 12.34
    start_y = 56.78
    nodes = {
        "node1": {"x": start_x, "y": start_y},
        "node2": {"x": start_x + 3000.0 / APPROX_AVG_LON_DEG_M, "y": start_y},
        "node3": {"x": start_x, "y": start_y + 100.0 / APPROX_AVG_LAT_DEG_M},
        "node4": {"x": start_x + 300.0 / APPROX_AVG_LON_DEG_M, "y": start_y},
        "node5": {"x": start_x + 10000.0 / APPROX_AVG_LON_DEG_M, "y": start_y}
    }
    edges = {
        ("node1", "node2"): 3000.0,
        ("node2", "node3"): 3000.0,
        ("node3", "node1"): 3000.0,
        ("node1", "node4"): 300.0,
        ("node4", "node5"): 10000.0,
        ("node5", "node1"): 10000.0
    }
    graph = FakeGraph(
        nodes = nodes,
        edges = edges
    )
    
    monkeypatch.setattr(
        loop,
        "haversine_distance_m",
        lambda y1, x1, y2, x2: 1000.0
    )
    monkeypatch.setattr(
        loop,
        "astar",
        lambda graph, source_node_id, target_node_id, weight = "length": ([source_node_id, target_node_id], 300.0)
    )

    with pytest.raises(loop.LoopNotFoundError):
        waypoints = loop.generate_loop_waypoints(
            graph = graph,
            start_node_id = "node1",
            target_distance_m = 500.0,
            n_waypoints = 3,
            min_ratio = 0.1,
            max_ratio = 0.5,
            max_nodes_per_sector = 2,
            enable_fallback = False
        )

    waypoints = loop.generate_loop_waypoints(
        graph = graph,
        start_node_id = "node1",
        target_distance_m = 500.0,
        n_waypoints = 3,
        min_ratio = 0.1,
        max_ratio = 0.5,
        max_nodes_per_sector = 2
    )

    assert len(waypoints) == 3
    assert len(set(waypoints)) == 3
    assert "node1" not in waypoints

def test_fallback_loop_variant_missing_waypoints_error() -> None:
    start_x = 12.34
    start_y = 56.78
    nodes = {
        "node1": {"x": start_x, "y": start_y},
        "node2": {"x": start_x + 3000.0 / APPROX_AVG_LON_DEG_M, "y": start_y}
    }
    edges = {
        ("node1", "node2"): 3000.0,
        ("node2", "node1"): 3000.0
    }
    graph = FakeGraph(
        nodes = nodes,
        edges = edges
    )

    with pytest.raises(loop.LoopNotFoundError):
        loop._fallback_loop_variant(
            graph = graph,
            start_node_id = "node1",
            start_x = start_x,
            start_y = start_y,
            target_distance_m = 6000.0,
            expected_part_len_m = 3000.0,
            n_waypoints = 3,
            weight = "length"
        )

# @pytest.mark.integration
# def test_loop_profile_comparison():
#     base_payload = {
#         "start_lat": 50.295769,
#         "start_lon": 18.955773,
#         "distance_km": 15.0,
#         "n_waypoints": 3,
#         "avoided_points": []
#     }

#     city_response = requests.post(
#         API_URL,
#         json = {**base_payload, "profile": "city"},
#         timeout = 180
#     )

#     mountain_response = requests.post(
#         API_URL,
#         json = {**base_payload, "profile": "mountain"},
#         timeout = 180
#     )

#     city = city_response.json()
#     mountain = mountain_response.json()

#     assert city["profile"] == "city"
#     assert mountain["profile"] == "mountain"
#     assert city["segments"] != mountain["segments"] or (
#         city["forest_gravel_percent"],
#         city["road_percent"]
#     ) != (
#         mountain["forest_gravel_percent"],
#         mountain["road_percent"]
#     )

@pytest.mark.integration
@pytest.mark.parametrize("distance_km", [2.0, 3.0, 4.0, 5.0, 7.0, 10.0, 12.0, 14.0])
def test_short_loop_performance(distance_km: float) -> None:
    payload = {
        "start_lat": 50.295769,
        "start_lon": 18.955773,
        "distance_km": distance_km,
        "profile": "city",
        "n_waypoints": 3,
        "avoided_points": []
    }

    start = time.perf_counter()
    response = requests.post(API_URL, json = payload, timeout = 180)
    duration_s = time.perf_counter() - start

    print(f"distance_km = {distance_km}: {duration_s:.2f}s")
    assert response.status_code == 200, response.text

@pytest.mark.integration
@pytest.mark.parametrize("distance_km", [15.0, 30.0, 45.0, 60.0, 80.0, 100.0])
def test_long_loop_duration_and_memory_usage(distance_km: float, tmp_path: Path) -> None:
    process = psutil.Process(16720)
    rss_before = process.memory_info().rss / (1024 ** 2)

    payload = {
        "start_lat": 50.295769,
        "start_lon": 18.955773,
        "distance_km": distance_km,
        "profile": "city",
        "n_waypoints": 3,
        "avoided_points": []
    }

    start = time.perf_counter()
    response = requests.post(API_URL, json = payload, timeout = 1000)
    duration_s = time.perf_counter() - start

    rss_after = process.memory_info().rss / (1024 ** 2)
    assert response.status_code == 200, response.text

    report_path = Path("long_route_perf.csv")
    write_header = not report_path.exists()
    with report_path.open("a", newline = "", encoding = "utf-8") as file:
        writer = csv.writer(file)
        if write_header:
            writer.writerow(["distance_km","duration_s","rss_before","rss_after","delta_rss"])
        writer.writerow([
            distance_km,
            round(duration_s, 2),
            round(rss_before, 2),
            round(rss_after, 2),
            round(rss_after - rss_before, 2)
        ])