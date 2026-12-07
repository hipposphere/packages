import 'json_discriminator.dart';
import 'json_encodable.dart';
import 'json_schema_parser.dart';

/// JSON Schema primitive type keywords supported by this package.
enum JsonSchemaType {
  /// JSON object values.
  object('object'),

  /// JSON array values.
  array('array'),

  /// JSON string values.
  string('string'),

  /// JSON integer values.
  integer('integer'),

  /// JSON number values.
  number('number'),

  /// JSON boolean values.
  boolean('boolean');

  const JsonSchemaType(this.wireValue);

  /// Keyword value written into serialized JSON Schema documents.
  final String wireValue;
}

/// Dart conversion strategy attached to [DartSchemaType] metadata.
enum DartSchemaConversion {
  /// Let generators choose the historical conversion for the schema shape.
  ///
  /// String schemas use value-wrapper conversion, while object, reference, and
  /// composite schemas use model conversion.
  infer,

  /// Convert with `Type(jsonValue)` when decoding and `value.value` when
  /// encoding.
  ///
  /// This is intended for extension types and small scalar wrappers.
  value,

  /// Convert with `Type.decode(jsonValue)` when decoding and `value.toJson()`
  /// when encoding.
  ///
  /// This is intended for classes and generated JSON models.
  model,
}

/// Dart-only type metadata used by generators when mapping JSON Schema values.
///
/// This metadata never appears in [JsonSchema.toJson]. It lets code generators
/// preserve a richer Dart type than the JSON value can express by itself, such
/// as an extension type backed by a string ID.
sealed class DartSchemaType {
  const DartSchemaType();

  /// Uses a concrete [Type] object as the generated Dart type.
  ///
  /// This is useful when the schema constant lives in the same library as the
  /// Dart type and the generator can resolve the type object.
  const factory DartSchemaType.type(Type type, {DartSchemaConversion conversion}) =
      DartConcreteSchemaType;

  /// Uses a source-level Dart type name with inferred conversion.
  ///
  /// Prefer [value] or [model] when the conversion is known. This constructor is
  /// kept for schemas that should use Dart Edge's historical schema-shape
  /// inference.
  const factory DartSchemaType.named(String name, {DartSchemaConversion conversion}) =
      DartNamedSchemaType;

  /// Uses a source-level Dart type name as a value wrapper.
  ///
  /// Generators decode with `Type(jsonValue)` and encode with `value.value`.
  const factory DartSchemaType.value(String name) = DartNamedSchemaType.value;

  /// Uses a source-level Dart type name as a JSON model.
  ///
  /// Generators decode with `Type.decode(jsonValue)` and encode with
  /// `value.toJson()`.
  const factory DartSchemaType.model(String name) = DartNamedSchemaType.model;

  /// Uses a generated model type parameter as the Dart type.
  ///
  /// This is intended for schemas shared by generic generated models.
  const factory DartSchemaType.parameter(String name) = DartGenericSchemaType;
}

/// Binds a JSON Schema value to a concrete Dart type.
final class DartConcreteSchemaType extends DartSchemaType {
  /// Creates metadata from a concrete Dart [Type].
  const DartConcreteSchemaType(this.type, {this.conversion = DartSchemaConversion.infer})
    : name = null;

  /// Creates metadata from a concrete Dart type name.
  ///
  /// This constructor is retained for generated code that needs a concrete type
  /// spelling but cannot pass a [Type] object.
  const DartConcreteSchemaType.named(this.name, {this.conversion = DartSchemaConversion.infer})
    : type = null;

  /// Concrete Dart type object, when available.
  final Type? type;

  /// Concrete Dart type name, when the type object is not available.
  final String? name;

  /// Conversion used by generators for this type.
  final DartSchemaConversion conversion;
}

/// Binds a JSON Schema value to a concrete Dart type by source name.
final class DartNamedSchemaType extends DartSchemaType {
  /// Creates metadata for a Dart type named [name].
  const DartNamedSchemaType(this.name, {this.conversion = DartSchemaConversion.infer});

  /// Creates metadata for a value-wrapper Dart type named [name].
  const DartNamedSchemaType.value(this.name) : conversion = DartSchemaConversion.value;

  /// Creates metadata for a JSON model Dart type named [name].
  const DartNamedSchemaType.model(this.name) : conversion = DartSchemaConversion.model;

  /// Source-level Dart type name.
  final String name;

  /// Conversion used by generators for this type.
  final DartSchemaConversion conversion;
}

/// Binds a JSON Schema value to a generated model type parameter.
final class DartGenericSchemaType extends DartSchemaType {
  /// Creates metadata for a generated type parameter named [name].
  const DartGenericSchemaType(this.name);

  /// Generated type parameter name.
  final String name;
}

/// Typed JSON Schema model used by route metadata and installed registries.
///
/// The model covers a practical, typed subset of JSON Schema suitable for
/// generated Dart contracts and schema registries.
/// Use [toJson] when a JSON-compatible schema map is needed for publication.
sealed class JsonSchema implements JsonEncodable {
  const JsonSchema._({
    this.id,
    this.title,
    this.description,
    this.enumValues = const <Object?>[],
    this.nullable = false,
    this.extensions = const <String, Object?>{},
  });

  /// Describes a value with no additional constraints.
  ///
  /// Serialization omits a `type` keyword, which means any JSON value is
  /// accepted by consumers that follow JSON Schema semantics.
  /// Parses a decoded JSON Schema document into the typed model.
  ///
  /// `type` (including `[type, "null"]` for [nullable]), `$ref`, `anyOf`,
  /// `oneOf`, `allOf`, `properties`, `required`, `additionalProperties`,
  /// `items`, `$defs` (and the older `definitions`), `enum`, `default`,
  /// `format`, string lengths, `pattern`, and numeric bounds map to typed
  /// fields. Every other keyword is kept in [extensions], so
  /// `JsonSchema.fromJson(json).toJson()` round-trips. A schema whose `type`
  /// lists several non-null types becomes a [JsonRawSchema].
  factory JsonSchema.fromJson(Map<String, Object?> json) => parseJsonSchema(json);

  const factory JsonSchema.any({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    Map<String, Object?> extensions,
  }) = JsonAnySchema;

  /// Describes a JSON object.
  ///
  /// [properties] maps JSON field names to their schemas. [required] contains
  /// the JSON field names that must be present. [additionalProperties] controls
  /// whether fields outside [properties] are accepted when serialized.
  const factory JsonSchema.object({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    Map<String, JsonSchema> properties,
    List<String> required,
    bool? additionalProperties,
    Map<String, JsonSchema> definitions,
    Map<String, Object?> extensions,
  }) = JsonObjectSchema;

  /// Describes a JSON array.
  ///
  /// When [items] is provided it describes every element in the array.
  const factory JsonSchema.array({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    JsonSchema? items,
    Map<String, Object?> extensions,
  }) = JsonArraySchema;

  /// Describes a value that may match any schema in [schemas].
  ///
  /// [discriminator] is serialized as the OpenAPI `discriminator` keyword.
  /// [dartType] is optional Dart-only metadata for generators and is not
  /// included in [toJson].
  const factory JsonSchema.anyOf(
    List<JsonSchema> schemas, {
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    JsonDiscriminator? discriminator,
    DartSchemaType? dartType,
    Map<String, Object?> extensions,
  }) = JsonAnyOfSchema;

  /// Describes a value that should match exactly one schema in [schemas].
  ///
  /// [discriminator] names the property that selects the matching schema and
  /// is serialized as the OpenAPI `discriminator` keyword:
  ///
  /// ```dart
  /// const event = JsonSchema.oneOf(
  ///   <JsonSchema>[
  ///     JsonSchema.componentRef('CreatedEvent'),
  ///     JsonSchema.componentRef('DeletedEvent'),
  ///   ],
  ///   discriminator: JsonDiscriminator(propertyName: 'type'),
  /// );
  /// ```
  ///
  /// [dartType] is optional Dart-only metadata for generators and is not
  /// included in [toJson].
  const factory JsonSchema.oneOf(
    List<JsonSchema> schemas, {
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    JsonDiscriminator? discriminator,
    DartSchemaType? dartType,
    Map<String, Object?> extensions,
  }) = JsonOneOfSchema;

  /// Describes a value that should satisfy every schema in [schemas].
  ///
  /// [dartType] is optional Dart-only metadata for generators and is not
  /// included in [toJson].
  const factory JsonSchema.allOf(
    List<JsonSchema> schemas, {
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    DartSchemaType? dartType,
    Map<String, Object?> extensions,
  }) = JsonAllOfSchema;

  /// Describes a JSON string.
  ///
  /// [format] is serialized as the JSON Schema `format` keyword. Dart Edge
  /// generators understand formats such as `date-time`, `binary`, `uuid`,
  /// `decimal`, and `int64` where relevant. [dartType] can bind the string to a
  /// richer Dart type, for example a string-backed extension type, without
  /// changing the serialized JSON Schema. [defaultValue] is serialized as the
  /// JSON Schema `default` annotation. [minLength] and [maxLength] are
  /// inclusive length bounds and [pattern] is an ECMA-262 regular expression,
  /// serialized under the JSON Schema keywords of the same names.
  const factory JsonSchema.string({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    String? defaultValue,
    String? format,
    int? minLength,
    int? maxLength,
    String? pattern,
    DartSchemaType? dartType,
    Map<String, Object?> extensions,
  }) = JsonStringSchema;

  /// Describes a JSON integer.
  ///
  /// [format] is serialized as the JSON Schema `format` keyword. [minimum] and
  /// [maximum] are inclusive numeric bounds. [defaultValue] is serialized as
  /// the JSON Schema `default` annotation.
  const factory JsonSchema.integer({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    int? defaultValue,
    String? format,
    num? minimum,
    num? maximum,
    Map<String, Object?> extensions,
  }) = JsonIntegerSchema;

  /// Describes a JSON number.
  ///
  /// [format] is serialized as the JSON Schema `format` keyword. [minimum] and
  /// [maximum] are inclusive numeric bounds. [defaultValue] is serialized as
  /// the JSON Schema `default` annotation.
  const factory JsonSchema.number({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    num? defaultValue,
    String? format,
    num? minimum,
    num? maximum,
    Map<String, Object?> extensions,
  }) = JsonNumberSchema;

  /// Describes a JSON boolean. [defaultValue] is serialized as the JSON Schema
  /// `default` annotation.
  const factory JsonSchema.boolean({
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool nullable,
    bool? defaultValue,
    Map<String, Object?> extensions,
  }) = JsonBooleanSchema;

  /// Describes a JSON Schema `$ref`.
  ///
  /// [ref] is written verbatim, for example `#/components/schemas/UserDto`.
  const factory JsonSchema.ref(
    String ref, {
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    Map<String, Object?> extensions,
  }) = JsonReferenceSchema;

  /// Describes a `$ref` into the OpenAPI components schema registry.
  ///
  /// [schemaId] is expanded to `#/components/schemas/<schemaId>`.
  const factory JsonSchema.componentRef(
    String schemaId, {
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    Map<String, Object?> extensions,
  }) = JsonReferenceSchema.component;

  /// Describes the JSON `null` value.
  ///
  /// Serializes as `{"type": "null"}`. Combine it with another schema in
  /// [JsonSchema.anyOf] to describe an optional value the way OpenAPI 3.1 and
  /// JSON Schema 2020-12 documents do.
  const factory JsonSchema.nullType({
    String? id,
    String? title,
    String? description,
    Map<String, Object?> extensions,
  }) = JsonNullSchema;

  /// Wraps an already-built JSON Schema map.
  ///
  /// Prefer typed factories for generated Dart contracts. Use [raw] when a
  /// schema keyword is not represented by the typed model yet.
  const factory JsonSchema.raw(
    Map<String, Object?> schema, {
    String? id,
    Map<String, Object?> extensions,
  }) = JsonRawSchema;

  /// Optional JSON Schema `$id`.
  final String? id;

  /// Optional human-readable schema title.
  final String? title;

  /// Optional human-readable schema description.
  final String? description;

  /// Optional set of exact JSON values accepted by this schema.
  final List<Object?> enumValues;

  /// Whether this schema also allows JSON `null`.
  final bool nullable;

  /// Custom JSON Schema keywords merged into [toJson].
  ///
  /// Use this for keywords the typed model does not represent, such as vendor
  /// extensions (`x-picker`, `x-resource`) or editor annotations. Values must
  /// be JSON-compatible. Every schema kind accepts extensions, and nested
  /// schemas serialize their own extensions in place.
  ///
  /// Keywords the schema emits itself win over a colliding extension key: the
  /// extension value is dropped from [toJson], and an assert rejects the
  /// collision in debug mode. Only keywords actually emitted count, so
  /// `JsonSchema.string(extensions: {'format': 'resource'})` writes
  /// `format: resource`, while also setting `format:` is a collision. Prefer
  /// the typed parameter when one exists.
  final Map<String, Object?> extensions;

  /// Returns a schema of the same runtime type with selected values replaced.
  ///
  /// A `null` argument keeps the existing value. Construct a schema directly
  /// when a nullable value needs to be cleared.
  JsonSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
  });

  /// Serializes this schema into a JSON-compatible map.
  ///
  /// Dart-only metadata such as [DartSchemaType] is intentionally omitted.
  @override
  Map<String, Object?> toJson() {
    return _withExtensions(<String, Object?>{
      r'$id': ?id,
      'title': ?title,
      'description': ?description,
      if (enumValues.isNotEmpty) 'enum': enumValues.toList(growable: false),
      ...toJsonKeywords(),
    });
  }

  /// Appends [extensions] to [keywords] without overriding emitted keywords.
  Map<String, Object?> _withExtensions(Map<String, Object?> keywords) {
    if (extensions.isEmpty) return keywords;
    assert(() {
      final collisions = extensions.keys.where(keywords.containsKey).toList();
      if (collisions.isNotEmpty) {
        throw StateError(
          'JsonSchema extensions collide with keywords the schema emits itself: '
          '${collisions.join(', ')}. Use the typed parameter instead.',
        );
      }
      return true;
    }());
    for (final entry in extensions.entries) {
      keywords.putIfAbsent(entry.key, () => entry.value);
    }
    return keywords;
  }

  /// Serializes the schema-specific JSON Schema keywords.
  ///
  /// Subclasses override this to add keywords such as `type`, `properties`,
  /// `items`, or `$ref`.
  Map<String, Object?> toJsonKeywords();
}

abstract base class _JsonTypedSchema extends JsonSchema {
  const _JsonTypedSchema({
    required this.type,
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable,
  }) : super._();

  final JsonSchemaType type;

  @override
  Map<String, Object?> toJsonKeywords() {
    return <String, Object?>{
      'type': nullable ? <String>[type.wireValue, 'null'] : type.wireValue,
      ...additionalKeywords(),
    };
  }

  Map<String, Object?> additionalKeywords();
}

/// JSON Schema value that accepts any JSON value.
final class JsonAnySchema extends JsonSchema {
  /// Creates an unconstrained JSON Schema value.
  const JsonAnySchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
  }) : super._();

  @override
  JsonAnySchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
  }) => JsonAnySchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
  );

  @override
  Map<String, Object?> toJsonKeywords() => const <String, Object?>{};
}

/// JSON Schema object value.
final class JsonObjectSchema extends _JsonTypedSchema {
  /// Creates an object schema.
  const JsonObjectSchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.properties = const <String, JsonSchema>{},
    this.required = const <String>[],
    this.additionalProperties,
    this.definitions = const <String, JsonSchema>{},
  }) : super(type: JsonSchemaType.object);

  /// Schemas keyed by JSON object field name.
  final Map<String, JsonSchema> properties;

  /// JSON object field names that must be present.
  final List<String> required;

  /// Whether fields outside [properties] are accepted.
  final bool? additionalProperties;

  /// Named reusable schemas, serialized under `$defs`.
  ///
  /// Reference one with [JsonReferenceSchema.definition] and resolve it with
  /// [JsonSchemaReferences.resolveReference].
  final Map<String, JsonSchema> definitions;

  @override
  JsonObjectSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    Map<String, JsonSchema>? properties,
    List<String>? required,
    bool? additionalProperties,
    Map<String, JsonSchema>? definitions,
  }) => JsonObjectSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    properties: properties ?? this.properties,
    required: required ?? this.required,
    additionalProperties: additionalProperties ?? this.additionalProperties,
    definitions: definitions ?? this.definitions,
  );

  @override
  Map<String, Object?> additionalKeywords() {
    return <String, Object?>{
      if (properties.isNotEmpty)
        'properties': <String, Object?>{
          for (final entry in properties.entries) entry.key: entry.value.toJson(),
        },
      if (required.isNotEmpty) 'required': required.toList(growable: false),
      'additionalProperties': ?additionalProperties,
      if (definitions.isNotEmpty)
        r'$defs': <String, Object?>{
          for (final entry in definitions.entries) entry.key: entry.value.toJson(),
        },
    };
  }
}

/// JSON Schema array value.
final class JsonArraySchema extends _JsonTypedSchema {
  /// Creates an array schema.
  const JsonArraySchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.items,
  }) : super(type: JsonSchemaType.array);

  /// Schema applied to every array element.
  final JsonSchema? items;

  @override
  JsonArraySchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    JsonSchema? items,
  }) => JsonArraySchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    items: items ?? this.items,
  );

  @override
  Map<String, Object?> additionalKeywords() {
    return <String, Object?>{if (items case final items?) 'items': items.toJson()};
  }
}

/// Base class for JSON Schema composition keywords.
sealed class JsonCompositeSchema extends JsonSchema {
  /// Creates a composite schema using [keyword].
  const JsonCompositeSchema(
    this.schemas, {
    required this.keyword,
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.discriminator,
    this.dartType,
  }) : super._();

  /// Candidate or constituent schemas used by the composition keyword.
  final List<JsonSchema> schemas;

  /// JSON Schema composition keyword, such as `anyOf`, `oneOf`, or `allOf`.
  final String keyword;

  /// Optional OpenAPI discriminator selecting a branch of [schemas].
  ///
  /// Only `anyOf` and `oneOf` schemas accept a discriminator.
  final JsonDiscriminator? discriminator;

  /// Optional Dart-only type metadata for generators.
  final DartSchemaType? dartType;

  @override
  JsonCompositeSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    List<JsonSchema>? schemas,
    JsonDiscriminator? discriminator,
    DartSchemaType? dartType,
  }) => switch (this) {
    JsonAnyOfSchema() => JsonAnyOfSchema(
      schemas ?? this.schemas,
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      extensions: extensions ?? this.extensions,
      enumValues: enumValues ?? this.enumValues,
      nullable: nullable ?? this.nullable,
      discriminator: discriminator ?? this.discriminator,
      dartType: dartType ?? this.dartType,
    ),
    JsonOneOfSchema() => JsonOneOfSchema(
      schemas ?? this.schemas,
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      extensions: extensions ?? this.extensions,
      enumValues: enumValues ?? this.enumValues,
      nullable: nullable ?? this.nullable,
      discriminator: discriminator ?? this.discriminator,
      dartType: dartType ?? this.dartType,
    ),
    JsonAllOfSchema() => JsonAllOfSchema(
      schemas ?? this.schemas,
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      extensions: extensions ?? this.extensions,
      enumValues: enumValues ?? this.enumValues,
      nullable: nullable ?? this.nullable,
      dartType: dartType ?? this.dartType,
    ),
  };

  @override
  Map<String, Object?> toJsonKeywords() {
    return <String, Object?>{
      keyword: schemas.map((schema) => schema.toJson()).toList(),
      if (nullable) 'nullable': true,
      'discriminator': ?discriminator?.toJson(),
    };
  }
}

/// JSON Schema `anyOf` composition.
final class JsonAnyOfSchema extends JsonCompositeSchema {
  /// Creates an `anyOf` schema.
  const JsonAnyOfSchema(
    super.schemas, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable,
    super.discriminator,
    super.dartType,
  }) : super(keyword: 'anyOf');
}

/// JSON Schema `oneOf` composition.
final class JsonOneOfSchema extends JsonCompositeSchema {
  /// Creates a `oneOf` schema.
  const JsonOneOfSchema(
    super.schemas, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable,
    super.discriminator,
    super.dartType,
  }) : super(keyword: 'oneOf');
}

/// JSON Schema `allOf` composition.
final class JsonAllOfSchema extends JsonCompositeSchema {
  /// Creates an `allOf` schema.
  const JsonAllOfSchema(
    super.schemas, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable,
    super.dartType,
  }) : super(keyword: 'allOf');
}

/// JSON Schema string value.
final class JsonStringSchema extends _JsonTypedSchema {
  /// Creates a string schema.
  const JsonStringSchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.defaultValue,
    this.format,
    this.minLength,
    this.maxLength,
    this.pattern,
    this.dartType,
  }) : assert(minLength == null || minLength >= 0, 'minLength must be non-negative.'),
       assert(maxLength == null || maxLength >= 0, 'maxLength must be non-negative.'),
       assert(
         minLength == null || maxLength == null || minLength <= maxLength,
         'minLength must not exceed maxLength.',
       ),
       super(type: JsonSchemaType.string);

  /// Optional JSON Schema string `format`.
  final String? format;

  /// Inclusive lower bound on the string length, serialized as `minLength`.
  final int? minLength;

  /// Inclusive upper bound on the string length, serialized as `maxLength`.
  final int? maxLength;

  /// ECMA-262 regular expression the string must match, serialized as
  /// `pattern`.
  final String? pattern;

  /// Optional JSON Schema `default` annotation.
  final String? defaultValue;

  /// Optional Dart-only type metadata for string code generation.
  final DartSchemaType? dartType;

  @override
  JsonStringSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    String? defaultValue,
    String? format,
    int? minLength,
    int? maxLength,
    String? pattern,
    DartSchemaType? dartType,
  }) => JsonStringSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    defaultValue: defaultValue ?? this.defaultValue,
    format: format ?? this.format,
    minLength: minLength ?? this.minLength,
    maxLength: maxLength ?? this.maxLength,
    pattern: pattern ?? this.pattern,
    dartType: dartType ?? this.dartType,
  );

  @override
  Map<String, Object?> additionalKeywords() {
    return <String, Object?>{
      'default': ?defaultValue,
      'format': ?format,
      'minLength': ?minLength,
      'maxLength': ?maxLength,
      'pattern': ?pattern,
    };
  }
}

/// JSON Schema integer value.
final class JsonIntegerSchema extends _JsonTypedSchema {
  /// Creates an integer schema.
  const JsonIntegerSchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.defaultValue,
    this.format,
    this.minimum,
    this.maximum,
  }) : super(type: JsonSchemaType.integer);

  /// Optional JSON Schema integer `format`.
  final String? format;

  /// Optional JSON Schema `default` annotation.
  final int? defaultValue;

  /// Inclusive lower bound for accepted integer values.
  final num? minimum;

  /// Inclusive upper bound for accepted integer values.
  final num? maximum;

  @override
  JsonIntegerSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    int? defaultValue,
    String? format,
    num? minimum,
    num? maximum,
  }) => JsonIntegerSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    defaultValue: defaultValue ?? this.defaultValue,
    format: format ?? this.format,
    minimum: minimum ?? this.minimum,
    maximum: maximum ?? this.maximum,
  );

  @override
  Map<String, Object?> additionalKeywords() {
    return <String, Object?>{
      'default': ?defaultValue,
      'format': ?format,
      'minimum': ?minimum,
      'maximum': ?maximum,
    };
  }
}

/// JSON Schema number value.
final class JsonNumberSchema extends _JsonTypedSchema {
  /// Creates a number schema.
  const JsonNumberSchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.defaultValue,
    this.format,
    this.minimum,
    this.maximum,
  }) : super(type: JsonSchemaType.number);

  /// Optional JSON Schema number `format`.
  final String? format;

  /// Optional JSON Schema `default` annotation.
  final num? defaultValue;

  /// Inclusive lower bound for accepted number values.
  final num? minimum;

  /// Inclusive upper bound for accepted number values.
  final num? maximum;

  @override
  JsonNumberSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    num? defaultValue,
    String? format,
    num? minimum,
    num? maximum,
  }) => JsonNumberSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    defaultValue: defaultValue ?? this.defaultValue,
    format: format ?? this.format,
    minimum: minimum ?? this.minimum,
    maximum: maximum ?? this.maximum,
  );

  @override
  Map<String, Object?> additionalKeywords() {
    return <String, Object?>{
      'default': ?defaultValue,
      'format': ?format,
      'minimum': ?minimum,
      'maximum': ?maximum,
    };
  }
}

/// JSON Schema boolean value.
final class JsonBooleanSchema extends _JsonTypedSchema {
  /// Creates a boolean schema.
  const JsonBooleanSchema({
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
    super.nullable = false,
    this.defaultValue,
  }) : super(type: JsonSchemaType.boolean);

  /// Optional JSON Schema `default` annotation.
  final bool? defaultValue;

  @override
  JsonBooleanSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    bool? defaultValue,
  }) => JsonBooleanSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
    nullable: nullable ?? this.nullable,
    defaultValue: defaultValue ?? this.defaultValue,
  );

  @override
  Map<String, Object?> additionalKeywords() => <String, Object?>{'default': ?defaultValue};
}

/// JSON Schema reference value.
final class JsonReferenceSchema extends JsonSchema {
  /// Creates a reference to [ref].
  const JsonReferenceSchema(
    this.ref, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
  }) : super._();

  /// Creates a reference to an OpenAPI component schema.
  const JsonReferenceSchema.component(
    String schemaId, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
  }) : ref = '#/components/schemas/$schemaId',
       super._();

  /// Creates a reference to the root schema's `$defs` entry [name].
  JsonReferenceSchema.definition(
    String name, {
    super.id,
    super.title,
    super.description,
    super.enumValues,
    super.extensions,
  }) : ref = '#/\$defs/${_escapePointerSegment(name)}',
       super._();

  /// Reference target written to the `$ref` keyword.
  final String ref;

  /// The `$defs` entry this reference names, or `null` when [ref] points
  /// elsewhere.
  String? get definitionName {
    for (final prefix in const [r'#/$defs/', '#/definitions/']) {
      if (ref.startsWith(prefix)) {
        final segment = ref.substring(prefix.length);
        if (segment.isEmpty || segment.contains('/')) return null;
        return segment.replaceAll('~1', '/').replaceAll('~0', '~');
      }
    }
    return null;
  }

  @override
  JsonReferenceSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    String? ref,
  }) => JsonReferenceSchema(
    ref ?? this.ref,
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
    enumValues: enumValues ?? this.enumValues,
  );

  @override
  Map<String, Object?> toJsonKeywords() => <String, Object?>{r'$ref': ref};
}

/// JSON Schema `null` value.
final class JsonNullSchema extends JsonSchema {
  /// Creates a schema accepting only JSON `null`.
  const JsonNullSchema({super.id, super.title, super.description, super.extensions})
    : super._(nullable: true);

  @override
  JsonNullSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
  }) => JsonNullSchema(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    extensions: extensions ?? this.extensions,
  );

  @override
  Map<String, Object?> toJsonKeywords() => const <String, Object?>{'type': 'null'};
}

/// JSON Schema value backed by an existing JSON-compatible map.
final class JsonRawSchema extends JsonSchema {
  /// Creates a raw schema wrapper around [schema].
  ///
  /// [extensions] are merged after [schema]; keys already in [schema] (and
  /// `$id`) win, following the same collision rule as typed schemas.
  const JsonRawSchema(this.schema, {super.id, super.extensions}) : super._();

  /// JSON-compatible schema map.
  final Map<String, Object?> schema;

  @override
  JsonRawSchema copyWith({
    String? id,
    String? title,
    String? description,
    List<Object?>? enumValues,
    bool? nullable,
    Map<String, Object?>? extensions,
    Map<String, Object?>? schema,
  }) {
    final updated = <String, Object?>{...schema ?? this.schema};
    if (title != null) updated['title'] = title;
    if (description != null) updated['description'] = description;
    if (enumValues != null) updated['enum'] = enumValues;
    if (nullable != null) updated['nullable'] = nullable;
    return JsonRawSchema(updated, id: id ?? this.id, extensions: extensions ?? this.extensions);
  }

  @override
  String? get id => super.id ?? _stringValue(r'$id');

  @override
  String? get title => _stringValue('title');

  @override
  String? get description => _stringValue('description');

  @override
  List<Object?> get enumValues {
    final values = schema['enum'];
    if (values is List<Object?>) {
      return values;
    }
    if (values is List) {
      return List<Object?>.unmodifiable(values);
    }
    return const <Object?>[];
  }

  @override
  Map<String, Object?> toJson() {
    return _withExtensions(<String, Object?>{...schema, r'$id': ?id});
  }

  @override
  Map<String, Object?> toJsonKeywords() => schema;

  String? _stringValue(String key) {
    final value = schema[key];
    return value is String ? value : null;
  }
}

String _escapePointerSegment(String segment) => segment.replaceAll('~', '~0').replaceAll('/', '~1');
