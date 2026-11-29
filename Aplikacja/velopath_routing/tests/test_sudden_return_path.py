from __future__ import annotations

import math
from typing import Any
import networkx as nx
import pytest

from src.astar import PathNotFoundError
from src import sudden_return

def _build_loop_graph() -> nx.MultiDiGraph:
    graph = nx.MultiDiGraph()
    nodes: dict[int, tuple[float, float]] = {
        "node1": (12.034, 56.078),
        "node2": (12.035, 56.078),
        "node3": (12.036, 56.079),
        "node4": (12.037, 56.079),
        "node5": (12.037, 56.08),
    }

    for node_id, (lat, lon) in nodes.items():
        graph.add_node(node_id, y = lat, x = lon)

    graph.add_edge(
        "node1",
        "node2",
        key = "edge1",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node2",
        "node3",
        key = "edge2",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node2",
        "node1",
        key = "edge3",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node3",
        "node2",
        key = "edge4",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node3",
        "node4",
        key = "edge5",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node4",
        "node5",
        key = "edge6",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )
    graph.add_edge(
        "node5",
        "node1",
        key = "edge7",
        length = 300.0,
        surface = "asphalt",
        highway = "secondary"
    )

    return graph

def test_path_to_edges() -> None:
    assert sudden_return._path_to_edges([1, 2, 3, 4, 5]) == {(1, 2), (2, 3), (3, 4), (4, 5)}
    assert sudden_return._path_to_edges([]) == set()
    assert sudden_return._path_to_edges([1]) == set()

def test_edge_base_weight() -> None:
    attributes = {
        "length": 300.0,
        "surface": "concrete",
        "highway": "cycleway"
    }

    assert sudden_return._edge_base_weight(
        attributes = attributes,
        weight_mode = "city_bike"
    ) == pytest.approx(280.5)
    assert sudden_return._edge_base_weight(
        attributes = attributes,
        weight_mode = "mountain_bike"
    ) == pytest.approx(293.25)
    assert sudden_return._edge_base_weight(
        attributes = attributes,
        weight_mode = "length"
    ) == pytest.approx(300.0)

def test_generate_sudden_return_path_repeat_penalty_and_cleaning_temp_attribute() -> None:
    graph = _build_loop_graph()
    driven_path = ["node1", "node2", "node3"]

    path, weight = sudden_return.generate_sudden_return_path(
        graph = graph,
        current_node_id = "node3",
        start_node_id = "node1",
        driven_path = driven_path,
        weight = "city_bike",
        reuse_penalty_multiplier = 5,
        penalize_both_directions = True
    )

    assert path == ["node3", "node4", "node5", "node1"]
    assert weight == pytest.approx(1260)
    
    for _, _, _, attributes in graph.edges(keys = True, data = True):
        assert "_return_weight" not in attributes

    path, weight = sudden_return.generate_sudden_return_path(
        graph = graph,
        current_node_id = "node3",
        start_node_id = "node1",
        driven_path = driven_path,
        weight = "city_bike",
        reuse_penalty_multiplier = 1,
        penalize_both_directions = True
    )

    assert path == ["node3", "node2", "node1"]
    assert weight == pytest.approx(840)
    
    for _, _, _, attributes in graph.edges(keys = True, data = True):
        assert "_return_weight" not in attributes

def test_generate_sudden_return_path_without_penalize_both_directions() -> None:
    graph = _build_loop_graph()
    driven_path = ["node1", "node2", "node3"]

    path, weight = sudden_return.generate_sudden_return_path(
        graph = graph,
        current_node_id = "node3",
        start_node_id = "node1",
        driven_path = driven_path,
        weight = "city_bike",
        reuse_penalty_multiplier = 5,
        penalize_both_directions = False
    )

    assert path == ["node3", "node2", "node1"]
    assert weight == pytest.approx(840)

def test_generate_sudden_return_path_clean_temp_attributes_on_path_not_found() -> None:
    graph = _build_loop_graph()
    graph.add_node("node6", y = 12.3456, x = 78.9123)
    driven_path = ["node1", "node2", "node3"]

    with pytest.raises(PathNotFoundError):
        sudden_return.generate_sudden_return_path(
            graph = graph,
            current_node_id = "node6",
            start_node_id = "node1",
            driven_path = driven_path
        )

    for _, _, _, attributes in graph.edges(keys = True, data = True):
        assert "_return_weight" not in attributes

def test_sudden_return_oneway_penalty_influence() -> None:
    graph = _build_loop_graph()
    graph["node1"]["node2"]["edge1"]["oneway"] = True
    graph.remove_edge("node2", "node1")
    driven_path = ["node1", "node2", "node3"]

    path, weight = sudden_return.generate_sudden_return_path(
        graph = graph,
        current_node_id = "node3",
        start_node_id = "node1",
        driven_path = driven_path,
        weight = "city_bike"
    )

    assert path == ["node3", "node4", "node5", "node1"]
    assert not math.isinf(weight)