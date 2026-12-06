from __future__ import annotations

from typing import Any, Hashable
from xml.etree import ElementTree as ET
import networkx as nx

def build_gpx_xml(
    graph: nx.MultiDiGraph,
    path: list[Hashable] | tuple[Hashable, ...],
    *,
    name: str = "Route",
    creator: str = "Velopath Routing",
    include_elevation: bool = False
) -> str:
    if not path:
        raise ValueError("Path cannot be empty.")

    gpx_namespace = "http://www.topografix.com/GPX/1/1"
    ET.register_namespace("", gpx_namespace)

    root = ET.Element(
        f"{{{gpx_namespace}}}gpx",
        attrib = {
            "version": "1.1",
            "creator": creator,
            "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
            "xsi:schemaLocation": (
                "http://www.topografix.com/GPX/1/1 "
                "http://www.topografix.com/GPX/1/1/gpx.xsd"
            )
        }
    )

    metadata = ET.SubElement(root, f"{{{gpx_namespace}}}metadata")
    meta_name = ET.SubElement(metadata, f"{{{gpx_namespace}}}name")
    meta_name.text = name

    track = ET.SubElement(root, f"{{{gpx_namespace}}}trk")
    track_name = ET.SubElement(track, f"{{{gpx_namespace}}}name")
    track_name.text = name

    track_segment = ET.SubElement(track, f"{{{gpx_namespace}}}trkseg")

    for node_id in path:
        if node_id not in graph.nodes:
            raise KeyError(f"The \"{node_id}\" node is missing in graph.")

        node = graph.nodes[node_id]
        if "x" not in node or "y" not in node:
            raise ValueError(f"Node \"{node_id}\" doesn't have the x and y coordinates")

        track_part = ET.SubElement(
            track_segment,
            f"{{{gpx_namespace}}}trkpt",
            attrib = {
                "lat": f"{float(node["y"]):.8f}",
                "lon": f"{float(node["x"]):.8f}"
            }
        )

        if include_elevation and node.get("elevation") is not None:
            elevation = ET.SubElement(track_part, f"{{{gpx_namespace}}}ele")
            elevation.text = f"{float(node["elevation"]):.2f}"

    ET.indent(root, space="   ")
    xml_body = ET.tostring(root, encoding="unicode")
    
    return f"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n{xml_body}\n"

def write_gpx_file(
    output_path: str,
    graph: nx.MultiDiGraph,
    path: list[Hashable] | tuple[Hashable, ...],
    *,
    name: str = "Route",
    creator: str = "Velopath Routing",
    include_elevation: bool = False
) -> str:
    gpx_content = build_gpx_xml(
        graph = graph,
        path = list(path),
        name = name,
        creator = creator,
        include_elevation = include_elevation
    )

    with open(output_path, "w", encoding = "utf-8") as file:
        file.write(gpx_content)

    return output_path