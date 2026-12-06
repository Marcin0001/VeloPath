import pytest
from xml.etree import ElementTree as ET
import networkx as nx
from typing import Any, Hashable
import xmlschema

from src import gpx_exporter

GPX_NAMESPACE = {"gpx": "http://www.topografix.com/GPX/1/1"}
SCHEMA_URL = "http://www.topografix.com/GPX/1/1/gpx.xsd"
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

def test_build_gpx_xml_valid_track_coordinates_and_elevation() -> None:
    graph = _build_example_graph()

    xml_str = gpx_exporter.build_gpx_xml(
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME,
        include_elevation = True
    )

    root = ET.fromstring(xml_str)

    assert root.attrib["version"] == "1.1"
    track_name = root.find("gpx:trk/gpx:name", GPX_NAMESPACE)
    assert track_name is not None and track_name.text == EXAMPLE_TRACK_NAME

    track_points = root.findall("gpx:trk/gpx:trkseg/gpx:trkpt", GPX_NAMESPACE)
    assert len(track_points) == len(EXAMPLE_PATH)
    for i in range(len(EXAMPLE_PATH)):
        node = graph.nodes[EXAMPLE_PATH[i]]
        assert float(track_points[i].attrib["lat"]) == pytest.approx(node["y"])
        assert float(track_points[i].attrib["lon"]) == pytest.approx(node["x"])
        elevation = track_points[i].find("gpx:ele", GPX_NAMESPACE)
        assert elevation is not None and elevation.text is not None
        assert float(elevation.text) == pytest.approx(node["elevation"])

def test_build_gpx_xml_not_including_elevation() -> None:
    graph = _build_example_graph()

    xml_str = gpx_exporter.build_gpx_xml(
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME
    )

    root = ET.fromstring(xml_str)
    track_points = root.findall("gpx:trk/gpx:trkseg/gpx:trkpt", GPX_NAMESPACE)
    for i in range(len(EXAMPLE_PATH)):
        assert track_points[i].find("gpx:ele", GPX_NAMESPACE) is None

def test_write_gpx_file_creates_file(tmp_path) -> None:
    graph = _build_example_graph()
    out_file = tmp_path / "route.gpx"
    written = gpx_exporter.write_gpx_file(
        output_path = str(out_file),
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME,
        include_elevation = True
    )

    assert written == str(out_file)
    assert out_file.exists()

    out_file_content = out_file.read_text(encoding = "utf-8")
    assert "<trkpt" in out_file_content

    root = ET.fromstring(out_file_content)
    track_points = root.findall("gpx:trk/gpx:trkseg/gpx:trkpt", GPX_NAMESPACE)
    assert len(track_points) == len(EXAMPLE_PATH)

    for node_id, track_point in zip(EXAMPLE_PATH, track_points):
        node = graph.nodes[node_id]
        assert float(track_point.attrib["lat"]) == pytest.approx(node["y"])
        assert float(track_point.attrib["lon"]) == pytest.approx(node["x"])
        elevation = track_point.find("gpx:ele", GPX_NAMESPACE)
        assert elevation is not None and elevation.text is not None
        assert float(elevation.text) == pytest.approx(node["elevation"])

def test_build_gpx_xml_raises_on_invalid_input() -> None:
    graph = _build_example_graph()

    with pytest.raises(ValueError):
        gpx_exporter.build_gpx_xml(graph, [])

    with pytest.raises(KeyError):
        gpx_exporter.build_gpx_xml(graph, ["new_node1"])

def test_build_gpx_xml_valid_gpx_1_1_schema() -> None:
    graph = _build_example_graph()
    
    xml_str = gpx_exporter.build_gpx_xml(
        graph = graph,
        path = EXAMPLE_PATH,
        name = EXAMPLE_TRACK_NAME,
        include_elevation = True
    )

    try:
        schema = xmlschema.XMLSchema(SCHEMA_URL)
    except Exception as ex:
        pytest.skip(f"Couldn't load GPX 1.1 schema: {ex}")

    schema.validate(xml_str)