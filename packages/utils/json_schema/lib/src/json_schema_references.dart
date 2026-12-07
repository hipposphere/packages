import 'json_schema.dart';
import 'json_schema_path.dart';

/// Resolves local `$ref`s against a root schema, typically one that holds
/// named types in [JsonObjectSchema.definitions].
extension JsonSchemaReferences on JsonSchema {
  /// The definitions of this root schema, or an empty map when it is not an
  /// object schema.
  Map<String, JsonSchema> get definitions => switch (this) {
    JsonObjectSchema(:final definitions) => definitions,
    _ => const <String, JsonSchema>{},
  };

  /// The schema a local [reference] such as `#/$defs/Case` or
  /// `#/properties/name` names within this root, or `null` when it does not
  /// resolve. Remote references are not followed.
  JsonSchema? resolveReference(String reference) {
    if (reference == '#') return this;
    return JsonSchemaPath.fromReference(reference)?.read(this);
  }

  /// Follows [node] through `$ref`s within this root until it reaches a schema
  /// that is not a reference. Returns the last reference when a target is
  /// missing or the references form a cycle.
  JsonSchema dereference(JsonSchema node) {
    var current = node;
    final seen = <String>{};
    while (current is JsonReferenceSchema && seen.add(current.ref)) {
      final target = resolveReference(current.ref);
      if (target == null) return current;
      current = target;
    }
    return current;
  }

  /// Every path in this root whose schema is a reference to `$defs` [name].
  Iterable<JsonSchemaPath> referencesTo(String name) sync* {
    for (final node in walkJsonSchema(this)) {
      if (node.schema case JsonReferenceSchema(:final definitionName) when definitionName == name) {
        yield node.path;
      }
    }
  }
}
