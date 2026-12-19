import 'json_schema.dart';
import 'json_schema_registry.dart';

/// Generates a public Dart model from a top-level constant schema.
///
/// ```dart
/// @GenerateJsonModel(name: 'User')
/// const userSchema = JsonSchema.object(properties: {'name': JsonSchema.string()});
/// ```
///
/// Add a generated part to the library and run `dart run build_runner build`.
/// For models with Dart type parameters, use [FromSchema] on a typedef.
final class GenerateJsonModel {
  const GenerateJsonModel({
    required this.name,
    this.registry,
    this.refs = const [],
    this.unknownVariant = false,
  });

  /// Public Dart type name, independent of the schema's identifier.
  final String name;

  /// Resolves schema references, including discriminated union branches.
  final JsonSchemaRegistry? registry;

  /// Existing Dart model types for referenced schemas.
  final List<SchemaRefModel> refs;

  /// Preserve unknown discriminator values in an unknown variant.
  final bool unknownVariant;
}

/// Generates a Dart model type from a const JSON Schema.
///
/// Use this on a type alias whose target is the generated private backing
/// class, for example:
///
/// ```dart
/// @FromSchema(
///   createUserInputSchema,
///   registry: userSchemas,
///   refs: [SchemaRefModel(UserDto)],
/// )
/// typedef CreateUserInput = _$CreateUserInput;
/// ```
///
/// A discriminated `oneOf` or `anyOf` schema whose branches are component
/// references to other generated models produces a sealed union type. Set
/// [unknownVariant] to decode unrecognized discriminator values into a
/// generated `Unknown` variant that preserves the raw JSON instead of throwing
/// a [FormatException].
final class FromSchema {
  const FromSchema(this.schema, {this.registry, this.refs = const [], this.unknownVariant = false});

  /// The schema used to infer the generated Dart model.
  final JsonSchema schema;

  /// Optional registry used for resolving schema references.
  final JsonSchemaRegistry? registry;

  /// Existing Dart model types used when this schema contains `$ref` values.
  final List<SchemaRefModel> refs;

  /// Whether generated discriminated unions keep unknown discriminator values.
  ///
  /// Applies to the root union and to unions declared inline in this schema.
  /// Streaming clients use this to stay forward compatible with servers that
  /// add new variants.
  final bool unknownVariant;
}

/// Binds a JSON Schema `$ref` to an existing Dart model type.
///
/// By default the schema id is inferred from [type], so
/// `SchemaRefModel(UserDto)` binds `JsonSchema.ref('UserDto')` to `UserDto`.
/// Use [schemaId] when the Dart class name and schema id differ.
///
/// When [type] is an imported typedef backed by a private generated class,
/// provide [schemaId] explicitly. The generators use it as the public model
/// name when the analyzer cannot resolve the private backing type.
final class SchemaRefModel {
  const SchemaRefModel(this.type, {this.schemaId});

  /// Existing Dart model type used for this schema reference.
  final Type type;

  /// Optional schema id override.
  final String? schemaId;
}
