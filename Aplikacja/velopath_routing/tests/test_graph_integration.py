import networkx as nx
import pytest
import osmnx as ox
import requests
from pathlib import Path
import pandas as pd

from src import graph_loader, astar, graph_part_cache, gps_snapping

API_URL = "http://127.0.0.1:8000/api/route/loop"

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

@pytest.mark.integration
@pytest.mark.parametrize("profile", ["city","mountain"])
def test_full_ui_dataset_generation(profile: str) -> None:
    payload = {
        "start_lat": 50.295769,
        "start_lon": 18.955773,
        "distance_km": 15.0,
        "profile": profile,
        "n_waypoints": 3,
        "avoided_points": []
    }

    response = requests.post(API_URL, json = payload, timeout = 180)
    assert response.status_code == 200, response.text
    data = response.json()

    required_keys = {
        "profile",
        "distance_km",
        "estimated_duration_min",
        "elevation_gain_m",
        "bike_path_percent",
        "forest_gravel_percent",
        "road_percent",
        "segments",
    }

    assert required_keys.issubset(data.keys())
    assert data["profile"] == profile
    assert data["distance_km"] > 0
    assert data["estimated_duration_min"] > 0
    assert data["elevation_gain_m"] >= 0

    percentage_sum = (
        data["bike_path_percent"]
        + data["forest_gravel_percent"]
        + data["road_percent"]
    )

    assert percentage_sum == pytest.approx(100.0)
    assert isinstance(data["segments"], list) and len(data["segments"]) > 0

    payload["avoided_points"] = [data["segments"][0]["points"][5]]
    response = requests.post(API_URL, json = payload, timeout = 180)
    assert response.status_code == 200, response.text
    data_with_avoided_points = response.json()

    assert data_with_avoided_points["segments"] != data["segments"]