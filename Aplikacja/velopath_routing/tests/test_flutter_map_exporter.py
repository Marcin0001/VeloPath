import pytest
import networkx as nx
from typing import Hashable

from src import flutter_map_exporter

EXAMPLE_PATH = ["node1", "node2", "node5", "node6", "node7", "node4", "node3", "node6", "node7", "node1", "node2", "node3"]
EXAMPLE_TRACK_NAME = "Example path for tests node1 -> node3"

def _build_example_graph() -> nx.MultiDiGraph:
    graph = nx.MultiDiGraph()
    nodes: dict[Hashable, tuple[float, float, float]] = {
        "node1": (12.034, 56.078, 512),
        "node2": (12.035, 56.078, 517),
        "node3": (12.036, 56.079, 523),
        "node4": (12.035, 56.079, 509),
        "node5": (12.036, 56.078, 513),
        "node6": (12.036, 56.077, 505),
        "node7": (12.036, 56.076, 508)
    }

    for node_id, (lat, lon, elevation) in nodes.items():
        graph.add_node(node_id, y = lat, x = lon, elevation = elevation)

    idx = 0
    edges: list[tuple[Hashable, Hashable, float]] = [
        ("node1", "node2", 500.0),
        ("node2", "node3", 300.0),
        ("node3", "node4", 400.0),
        ("node2", "node5", 300.0),
        ("node4", "node5", 400.0),
        ("node5", "node6", 500.0),
        ("node6", "node7", 400.0),
        ("node7", "node1", 600.0),
        ("node7", "node4", 400.0),
        ("node4", "node3", 300.0),
        ("node3", "node6", 400.0)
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

def test_build_flutter_map_route_payload_with_elevation() -> None:
    graph = _build_example_graph()
    payload = flutter_map_exporter.build_flutter_map_route_payload(
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME,
        include_elevation = True
    )

    assert payload["name"] == EXAMPLE_TRACK_NAME
    assert len(payload["points"]) == len(EXAMPLE_PATH)

    for node_id, point in zip(EXAMPLE_PATH, payload["points"]):
        node = graph.nodes[node_id]
        assert point["lat"] == pytest.approx(node["y"])
        assert point["lon"] == pytest.approx(node["x"])
        assert point["elevation"] == pytest.approx(node["elevation"])

    assert payload["bounds"] == {
        "minLat": pytest.approx(12.034),
        "maxLat": pytest.approx(12.036),
        "minLon": pytest.approx(56.076),
        "maxLon": pytest.approx(56.079)
    }

def test_build_flutter_map_route_payload_without_elevation() -> None:
    graph = _build_example_graph()
    payload = flutter_map_exporter.build_flutter_map_route_payload(
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME
    )

    assert all("elevation" not in point for point in payload["points"])

def test_build_flutter_map_route_payload_invalid_inputs() -> None:
    graph = _build_example_graph()
    
    with pytest.raises(ValueError):
        flutter_map_exporter.build_flutter_map_route_payload(graph, [])

    with pytest.raises(KeyError):
        flutter_map_exporter.build_flutter_map_route_payload(graph, ["new_node1"])

    graph.add_node("new_node2", elevation = 100.0)
    with pytest.raises(ValueError):
        flutter_map_exporter.build_flutter_map_route_payload(
            graph = graph,
            path = ["node1", "node2", "new_node2", "node5", "node3", "node2"]
        )