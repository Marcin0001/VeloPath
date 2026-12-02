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