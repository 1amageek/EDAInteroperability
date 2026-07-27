import CircuiteFoundation
import Foundation
import OpenROADInteroperability

public struct OpenROADProcessResult: Sendable, Hashable, Codable {
  public let executionPlan: InteroperabilityExecutionPlan
  public let tool: ProducerIdentity
  public let runDirectoryURL: URL
  public let importedDesign: OpenROADDEFImport
  public let inputArtifacts: [ArtifactReference]
  public let outputArtifacts: [ArtifactReference]
  public let provenance: ExecutionProvenance

  public init(
    executionPlan: InteroperabilityExecutionPlan,
    tool: ProducerIdentity,
    runDirectoryURL: URL,
    importedDesign: OpenROADDEFImport,
    inputArtifacts: [ArtifactReference],
    outputArtifacts: [ArtifactReference],
    provenance: ExecutionProvenance
  ) {
    self.executionPlan = executionPlan
    self.tool = tool
    self.runDirectoryURL = runDirectoryURL
    self.importedDesign = importedDesign
    self.inputArtifacts = inputArtifacts
    self.outputArtifacts = outputArtifacts
    self.provenance = provenance
  }
}
