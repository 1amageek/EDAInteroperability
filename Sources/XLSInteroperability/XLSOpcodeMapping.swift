import LogicIR
import LogicDesignSerialization

enum XLSOpcodeMapping {
  static func canonicalKind(for opcode: String) -> LogicDataflowOperationKind? {
    mappings[opcode]
  }

  private static let mappings: [String: LogicDataflowOperationKind] = [
    "literal": .literal,
    "identity": .identity,
    "add": .add,
    "sub": .subtract,
    "smul": .signedMultiply,
    "umul": .unsignedMultiply,
    "sdiv": .signedDivide,
    "udiv": .unsignedDivide,
    "smod": .signedModulo,
    "umod": .unsignedModulo,
    "neg": .negate,
    "not": .bitwiseNot,
    "and": .bitwiseAnd,
    "nand": .bitwiseNand,
    "or": .bitwiseOr,
    "nor": .bitwiseNor,
    "xor": .bitwiseXor,
    "and_reduce": .reduceAnd,
    "or_reduce": .reduceOr,
    "xor_reduce": .reduceXor,
    "eq": .equal,
    "ne": .notEqual,
    "sge": .signedGreaterThanOrEqual,
    "sgt": .signedGreaterThan,
    "sle": .signedLessThanOrEqual,
    "slt": .signedLessThan,
    "uge": .unsignedGreaterThanOrEqual,
    "ugt": .unsignedGreaterThan,
    "ule": .unsignedLessThanOrEqual,
    "ult": .unsignedLessThan,
    "shll": .shiftLeftLogical,
    "shra": .shiftRightArithmetic,
    "shrl": .shiftRightLogical,
    "concat": .concatenate,
    "reverse": .reverseBits,
    "tuple": .tuple,
    "tuple_index": .tupleIndex,
    "after_all": .afterAll,
    "state_read": .stateRead,
    "next_value": .nextValue,
    "send": .send,
    "receive": .receive,
  ]
}
