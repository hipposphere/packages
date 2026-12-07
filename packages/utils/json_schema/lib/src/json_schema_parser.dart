import 'json_discriminator.dart';
import 'json_schema.dart';

/// Parses a decoded JSON Schema map. Use [JsonSchema.fromJson].
JsonSchema parseJsonSchema(Map<String, Object?> json) => _Parser(json).parse();

final class _Parser {
  _Parser(Map<String, Object?> json) : _rest = <String, Object?>{...json};

  final Map<String, Object?> _rest;

  JsonSchema parse() {
    final id = _take<String>(r'$id');
    final title = _take<String>('title');
    final description = _take<String>('description');
    final enumValues = _takeList('enum') ?? const <Object?>[];
    final nullableKeyword = _take<bool>('nullable');
    var nullable = nullableKeyword ?? false;

    if (_rest[r'$ref'] case final String ref) {
      _rest.remove(r'$ref');
      return JsonReferenceSchema(
        ref,
        id: id,
        title: title,
        description: description,
        enumValues: enumValues,
        extensions: _extensions(),
      );
    }

    for (final keyword in const ['anyOf', 'oneOf', 'allOf']) {
      final branches = _rest[keyword];
      if (branches is! List || branches.any((branch) => branch is! Map)) continue;
      if (_rest.containsKey('type')) break;
      _rest.remove(keyword);
      final schemas = <JsonSchema>[
        for (final branch in branches) parseJsonSchema(_map(branch as Map)),
      ];
      final discriminator = _discriminator(keyword);
      final extensions = _extensions();
      return switch (keyword) {
        'anyOf' => JsonAnyOfSchema(
          schemas,
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          discriminator: discriminator,
          extensions: extensions,
        ),
        'oneOf' => JsonOneOfSchema(
          schemas,
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          discriminator: discriminator,
          extensions: extensions,
        ),
        _ => JsonAllOfSchema(
          schemas,
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          extensions: extensions,
        ),
      };
    }

    String? type;
    switch (_rest['type']) {
      case final String value:
        type = value;
      case final List<Object?> values when values.every((value) => value is String):
        final types = values.cast<String>().where((value) => value != 'null').toSet();
        if (types.length > 1) return _raw(id, title, description, enumValues, nullableKeyword);
        if (types.length == values.length - 1) nullable = true;
        type = types.isEmpty ? 'null' : types.single;
      case null:
        type = _rest.containsKey('properties') ? 'object' : null;
      default:
        return _raw(id, title, description, enumValues, nullableKeyword);
    }

    final known = switch (type) {
      null => true,
      'object' || 'array' || 'string' || 'integer' || 'number' || 'boolean' || 'null' => true,
      _ => false,
    };
    if (!known) return _raw(id, title, description, enumValues, nullableKeyword);
    _rest.remove('type');

    switch (type) {
      case 'object':
        final properties = _takeSchemas('properties') ?? const <String, JsonSchema>{};
        final required = _takeList('required')?.whereType<String>().toList() ?? const <String>[];
        final additionalProperties = _take<bool>('additionalProperties');
        final definitions = <String, JsonSchema>{
          ...?_takeSchemas('definitions'),
          ...?_takeSchemas(r'$defs'),
        };
        return JsonObjectSchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          properties: properties,
          required: required,
          additionalProperties: additionalProperties,
          definitions: definitions,
          extensions: _extensions(),
        );
      case 'array':
        JsonSchema? items;
        if (_rest['items'] case final Map<Object?, Object?> map) {
          _rest.remove('items');
          items = parseJsonSchema(_map(map));
        }
        return JsonArraySchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          items: items,
          extensions: _extensions(),
        );
      case 'string':
        final minLength = _take<int>('minLength');
        final maxLength = _take<int>('maxLength');
        final validLengths =
            (minLength == null || minLength >= 0) &&
            (maxLength == null || maxLength >= 0) &&
            (minLength == null || maxLength == null || minLength <= maxLength);
        return JsonStringSchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          defaultValue: _take<String>('default'),
          format: _take<String>('format'),
          minLength: validLengths ? minLength : null,
          maxLength: validLengths ? maxLength : null,
          pattern: _take<String>('pattern'),
          extensions: _extensions(),
        );
      case 'integer':
        final defaultValue = _rest['default'];
        final integerDefault = switch (defaultValue) {
          final int value => value,
          final double value when value == value.roundToDouble() => value.toInt(),
          _ => null,
        };
        if (integerDefault != null) _rest.remove('default');
        return JsonIntegerSchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          defaultValue: integerDefault,
          format: _take<String>('format'),
          minimum: _take<num>('minimum'),
          maximum: _take<num>('maximum'),
          extensions: _extensions(),
        );
      case 'number':
        return JsonNumberSchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          defaultValue: _take<num>('default'),
          format: _take<String>('format'),
          minimum: _take<num>('minimum'),
          maximum: _take<num>('maximum'),
          extensions: _extensions(),
        );
      case 'boolean':
        return JsonBooleanSchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          nullable: nullable,
          defaultValue: _take<bool>('default'),
          extensions: _extensions(),
        );
      case 'null':
        if (enumValues.isNotEmpty) _rest['enum'] = enumValues;
        return JsonNullSchema(
          id: id,
          title: title,
          description: description,
          extensions: _extensions(),
        );
      default:
        if (nullable) _rest['nullable'] = true;
        return JsonAnySchema(
          id: id,
          title: title,
          description: description,
          enumValues: enumValues,
          extensions: _extensions(),
        );
    }
  }

  T? _take<T>(String key) {
    final value = _rest[key];
    if (value is! T) return null;
    _rest.remove(key);
    return value;
  }

  List<Object?>? _takeList(String key) {
    final value = _rest[key];
    if (value is! List) return null;
    _rest.remove(key);
    return List<Object?>.unmodifiable(value);
  }

  Map<String, JsonSchema>? _takeSchemas(String key) {
    final value = _rest[key];
    if (value is! Map || value.values.any((schema) => schema is! Map)) return null;
    _rest.remove(key);
    return <String, JsonSchema>{
      for (final entry in value.entries) '${entry.key}': parseJsonSchema(_map(entry.value as Map)),
    };
  }

  JsonDiscriminator? _discriminator(String keyword) {
    if (keyword == 'allOf') return null;
    final value = _rest['discriminator'];
    if (value is! Map || value['propertyName'] is! String) return null;
    final mapping = value['mapping'];
    if (mapping != null && (mapping is! Map || mapping.values.any((target) => target is! String))) {
      return null;
    }
    _rest.remove('discriminator');
    return JsonDiscriminator(
      propertyName: value['propertyName'] as String,
      mapping: <String, String>{
        if (mapping is Map)
          for (final entry in mapping.entries) '${entry.key}': entry.value as String,
      },
    );
  }

  Map<String, Object?> _extensions() => Map<String, Object?>.unmodifiable(_rest);

  JsonRawSchema _raw(
    String? id,
    String? title,
    String? description,
    List<Object?> enumValues,
    bool? nullable,
  ) => JsonRawSchema(<String, Object?>{
    'title': ?title,
    'description': ?description,
    if (enumValues.isNotEmpty) 'enum': enumValues,
    'nullable': ?nullable,
    ..._rest,
  }, id: id);
}

Map<String, Object?> _map(Map<Object?, Object?> value) => <String, Object?>{
  for (final entry in value.entries) '${entry.key}': entry.value,
};
