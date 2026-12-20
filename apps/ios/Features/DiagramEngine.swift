import Foundation

public enum DiagramNodeKind: String, CaseIterable, Codable, Sendable {
    case server = "Server"
    case firewall = "Firewall"
    case switchNode = "Switch"
    case database = "Database"
    case cloud = "Cloud"
    case process = "Process"
}

public struct DiagramNode: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var kind: DiagramNodeKind
    public var label: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var colorHex: String

    public init(
        id: UUID = UUID(),
        kind: DiagramNodeKind,
        label: String,
        x: Double,
        y: Double,
        width: Double = 130,
        height: Double = 64,
        colorHex: String = "#0EA5E9"
    ) {
        self.id = id
        self.kind = kind
        self.label = label
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.colorHex = colorHex
    }
}

public struct DiagramEdge: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var sourceId: UUID
    public var targetId: UUID
    public var label: String

    public init(id: UUID = UUID(), sourceId: UUID, targetId: UUID, label: String = "") {
        self.id = id
        self.sourceId = sourceId
        self.targetId = targetId
        self.label = label
    }
}

public struct DiagramDocumentModel: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var nodes: [DiagramNode]
    public var edges: [DiagramEdge]

    public init(id: UUID = UUID(), title: String = "Architecture Diagram", nodes: [DiagramNode] = [], edges: [DiagramEdge] = []) {
        self.id = id
        self.title = title
        self.nodes = nodes
        self.edges = edges
    }

    public static func sampleInfrastructure() -> DiagramDocumentModel {
        let fw = DiagramNode(kind: .firewall, label: "Edge Firewall", x: 180, y: 60, colorHex: "#EF4444")
        let gw = DiagramNode(kind: .server, label: "Aegis Gateway", x: 180, y: 170, colorHex: "#0EA5E9")
        let db = DiagramNode(kind: .database, label: "PostgreSQL", x: 80, y: 290, colorHex: "#10B981")
        let ai = DiagramNode(kind: .cloud, label: "Ollama + Qdrant", x: 280, y: 290, colorHex: "#6366F1")
        return DiagramDocumentModel(
            title: "Aegis Core Topology",
            nodes: [fw, gw, db, ai],
            edges: [
                DiagramEdge(sourceId: fw.id, targetId: gw.id, label: "TLS 443"),
                DiagramEdge(sourceId: gw.id, targetId: db.id, label: "SQL"),
                DiagramEdge(sourceId: gw.id, targetId: ai.id, label: "RAG")
            ]
        )
    }

    /// Exports to draw.io (.drawio) mxGraphModel XML format
    public func exportDrawioXML() -> String {
        var cells = """
              <mxCell id="0"/>
              <mxCell id="1" parent="0"/>
        """
        for node in nodes {
            let escaped = node.label
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\"", with: "&quot;")
            cells += """
                  <mxCell id="\(node.id.uuidString)" value="\(escaped)" style="rounded=1;whiteSpace=wrap;html=1;fillColor=\(node.colorHex);fontColor=#ffffff;" vertex="1" parent="1">
                    <mxGeometry x="\(Int(node.x))" y="\(Int(node.y))" width="\(Int(node.width))" height="\(Int(node.height))" as="geometry"/>
                  </mxCell>
            """
        }
        for edge in edges {
            cells += """
                  <mxCell id="\(edge.id.uuidString)" value="\(edge.label)" style="edgeStyle=orthogonalEdgeStyle;rounded=0;html=1;" edge="1" parent="1" source="\(edge.sourceId.uuidString)" target="\(edge.targetId.uuidString)">
                    <mxGeometry relative="1" as="geometry"/>
                  </mxCell>
            """
        }
        return """
        <mxfile host="AegisDiagramStudio" version="1.0">
          <diagram id="\(id.uuidString)" name="\(title)">
            <mxGraphModel dx="1000" dy="800" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="827" pageHeight="1169">
              <root>
        \(cells)
              </root>
            </mxGraphModel>
          </diagram>
        </mxfile>
        """
    }
}
