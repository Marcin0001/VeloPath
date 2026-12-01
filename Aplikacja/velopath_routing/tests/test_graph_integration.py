import networkx as nx
import pytest
import osmnx as ox
from pathlib import Path
import pandas as pd

from src import graph_loader, astar, graph_part_cache, gps_snapping

@pytest.mark.integration
def test_fetch_bike_graph_real_osmnx() -> None:
    lat, lon = 50.295769, 18.955773

    graph = graph_loader.fetch_bike_graph(
        lat = lat,
        lon = lon,
        target_distance_km = 0.5,
        clean_graph = False
    )

    assert isinstance(graph, nx.MultiDiGraph)
    assert graph.number_of_edges() > 0
    assert graph.number_of_nodes() > 0
    assert isinstance(graph.graph.get("forbidden_turns"), set)

    for _, node in graph.nodes(data = True):
        assert "x" in node and "y" in node

    for _, _, _, edge in graph.edges(keys = True, data = True):
        assert edge.get("length", 0) > 0

def test_fetch_bike_graph_pipeline_with_set_graph(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> None:
    graph = nx.MultiDiGraph()

    graph.add_node("node1", x = 11.111, y = 11.111)
    graph.add_node("node2", x = 11.112, y = 11.111)
    graph.add_node("node3", x = 11.113, y = 11.111)
    graph.add_node("node4", x = 11.114, y = 11.111)

    graph.add_edge("node1", "node2", key = "edge1", osmid = 1, length = 300.0)
    graph.add_edge("node2", "node3", key = "edge2", osmid = 2, length = 300.0)
    graph.add_edge("node3", "node1", key = "edge3", osmid = 3, length = 300.0)
    graph.add_edge("node2", "node4", key = "edge4", osmid = 4, length = 300.0)

    call_count = {
        "graph_from_bbox": 0,
        "features_from_bbox": 0
    }

    fake_features = pd.DataFrame([
        {
            "restriction": "no_left_turn",
            "members": [
                {"role": "from", "ref": 1},
                {"role": "via", "ref": "node2"},
                {"role": "to", "ref": 4}
            ]
        }
    ])

    def fake_graph_from_bbox(*args, **kwargs):
        call_count["graph_from_bbox"] += 1
        return graph

    def fake_features_from_bbox(*args, **kwargs):
        call_count["features_from_bbox"] += 1
        return fake_features

    monkeypatch.setattr(
        graph_loader.ox,
        "graph_from_bbox",
        fake_graph_from_bbox
    )

    monkeypatch.setattr(
        graph_loader.ox,
        "features_from_bbox",
        fake_features_from_bbox
    )

    monkeypatch.setattr(
        graph_loader,
        "GraphPartCache",
        lambda: graph_part_cache.GraphPartCache(cache_dir = tmp_path)
    )

    graph = graph_loader.fetch_bike_graph(
        lat = 11.111,
        lon = 11.111,
        target_distance_km = 1.0,
        clean_graph = True,
        start_node = 1
    )

    assert call_count["graph_from_bbox"] == 1
    assert call_count["features_from_bbox"] == 1
    assert "node4" not in graph.nodes
    assert ("node1", "node2", "node4") in graph.graph["forbidden_turns"]

def test_clean_osm_graph_real_example_0_5_km() -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / "graph_sample_0_5_km.graphml")

    one_degree_node_count = 0
    for _, deg in graph.degree():
        if deg == 1:
            one_degree_node_count += 1
    assert one_degree_node_count != 0

    clean_graph = graph_loader.clean_osm_graph(graph)

    one_degree_node_count = 0
    for _, deg in clean_graph.degree():
        if deg == 1:
            one_degree_node_count += deg
    assert one_degree_node_count == 0

def test_clean_osm_graph_real_example_2_0_km() -> None:
    graph = ox.load_graphml(Path(__file__).resolve().parent / "graph_samples" / "graph_sample_2_0_km.graphml")

    one_degree_node_count = 0
    for _, deg in graph.degree():
        if deg == 1:
            one_degree_node_count += 1
    assert one_degree_node_count != 0

    clean_graph = graph_loader.clean_osm_graph(graph)

    one_degree_node_count = 0
    for _, deg in clean_graph.degree():
        if deg == 1:
            one_degree_node_count += 1
    assert one_degree_node_count == 0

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