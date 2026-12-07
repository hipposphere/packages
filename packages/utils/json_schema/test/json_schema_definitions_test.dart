import 'package:json_schema/json_schema.dart';
import 'package:test/test.dart';

void main() {
  final root = JsonObjectSchema(
    properties: <String, JsonSchema>{
      'cases': JsonArraySchema(items: JsonReferenceSchema.definition('Case')),
      'lead': JsonReferenceSchema.definition('Case'),
    },
    definitions: const <String, JsonSchema>{
      'Case': JsonObjectSchema(
        title: 'Case',
        properties: <String, JsonSchema>{'name': JsonStringSchema()},
        required: <String>['name'],
      ),
      'Alias': JsonReferenceSchema(r'#/$defs/Case'),
      'Loop': JsonReferenceSchema(r'#/$defs/Loop'),
    },
  );

  group(r'$defs', () {
    test(r'serialize under $defs and round-trip through fromJson', () {
      final json = root.toJson();
      expect((json[r'$defs']! as Map)['Case'], {
        'title': 'Case',
        'type': 'object',
        'properties': {
          'name': {'type': 'string'},
        },
        'required': ['name'],
      });
      expect(JsonSchema.fromJson(json).toJson(), json);
    });

    test('definition references escape and decode their name', () {
      final reference = JsonReferenceSchema.definition('a/b~c');
      expect(reference.ref, r'#/$defs/a~1b~0c');
      expect(reference.definitionName, 'a/b~c');
      expect(const JsonReferenceSchema('#/definitions/Old').definitionName, 'Old');
      expect(const JsonReferenceSchema('#/properties/x').definitionName, isNull);
    });

    test('paths address, replace and walk definitions', () {
      final path = JsonSchemaPath.root.definition('Case').property('name');
      expect(path.read(root), isA<JsonStringSchema>());
      expect(path.toJsonPointer(), JsonPointer(r'/$defs/Case/properties/name'));
      final replaced = path.replace(root, const JsonIntegerSchema())!;
      expect(path.read(replaced), isA<JsonIntegerSchema>());
      expect(walkJsonSchema(root).map((node) => node.path), contains(path));
    });

    test('paths parse back from pointers and references', () {
      final path = JsonSchemaPath.root.property('cases').items.anyOf(1).definition('x');
      expect(JsonSchemaPath.fromJsonPointer(path.toJsonPointer()), path);
      expect(JsonSchemaPath.fromReference(r'#/$defs/Case'), JsonSchemaPath.root.definition('Case'));
      expect(JsonSchemaPath.fromReference('#/unknown/x'), isNull);
      expect(JsonSchemaPath.fromReference('other.json#/a'), isNull);
    });
  });

  group('references', () {
    test('resolve and dereference local references', () {
      expect(root.resolveReference(r'#/$defs/Case')?.title, 'Case');
      expect(root.resolveReference('#'), same(root));
      expect(root.resolveReference(r'#/$defs/Missing'), isNull);
      expect(root.dereference(root.definitions['Alias']!).title, 'Case');
      expect(root.dereference(root.definitions['Loop']!), isA<JsonReferenceSchema>());
      expect(root.dereference(const JsonStringSchema()), isA<JsonStringSchema>());
    });

    test('find the uses of a definition', () {
      expect(root.referencesTo('Case'), [
        JsonSchemaPath.root.property('cases').items,
        JsonSchemaPath.root.property('lead'),
        JsonSchemaPath.root.definition('Alias'),
      ]);
    });
  });

  group('fromJson', () {
    test('parses typed keywords and keeps unknown ones as extensions', () {
      final schema = JsonSchema.fromJson(const {
        'type': ['string', 'null'],
        'title': 'Name',
        'format': 'resource',
        'x-resource': 'recording',
        'minLength': 1,
        'default': 'a',
        'enum': ['a', 'b'],
      });
      expect(schema, isA<JsonStringSchema>());
      final string = schema as JsonStringSchema;
      expect(string.nullable, isTrue);
      expect(string.format, 'resource');
      expect(string.minLength, 1);
      expect(string.defaultValue, 'a');
      expect(string.enumValues, ['a', 'b']);
      expect(string.extensions, {'x-resource': 'recording'});
    });

    test('parses every kind', () {
      expect(
        JsonSchema.fromJson(const {'type': 'integer', 'default': 2.0}),
        isA<JsonIntegerSchema>(),
      );
      expect(
        (JsonSchema.fromJson(const {
          'type': 'integer',
          'default': 2.0,
        }) as JsonIntegerSchema).defaultValue,
        2,
      );
      expect(JsonSchema.fromJson(const {'type': 'number', 'minimum': 0}), isA<JsonNumberSchema>());
      expect(
        JsonSchema.fromJson(const {'type': 'boolean', 'default': true}),
        isA<JsonBooleanSchema>(),
      );
      expect(JsonSchema.fromJson(const {'type': 'null'}), isA<JsonNullSchema>());
      expect(JsonSchema.fromJson(const {}), isA<JsonAnySchema>());
      expect(JsonSchema.fromJson(const {'properties': {}}), isA<JsonObjectSchema>());
      expect(
        (JsonSchema.fromJson(const {
          'type': 'array',
          'items': {'type': 'string'},
        }) as JsonArraySchema).items,
        isA<JsonStringSchema>(),
      );
      final oneOf = JsonSchema.fromJson(const {
        'oneOf': [
          {r'$ref': '#/components/schemas/A'},
          {'type': 'boolean'},
        ],
        'discriminator': {'propertyName': 'kind'},
      });
      expect(oneOf, isA<JsonOneOfSchema>());
      expect((oneOf as JsonOneOfSchema).discriminator?.propertyName, 'kind');
      expect(
        JsonSchema.fromJson(const {
          'type': ['string', 'integer'],
        }),
        isA<JsonRawSchema>(),
      );
    });

    test('reads the older definitions keyword', () {
      final schema = JsonSchema.fromJson(const {
        'type': 'object',
        'definitions': {
          'A': {'type': 'string'},
        },
      });
      expect(schema.definitions.keys, ['A']);
    });

    test('round-trips documents', () {
      const documents = <Map<String, Object?>>[
        {
          'type': 'object',
          'title': 'Step',
          'properties': {
            'count': {'type': 'integer', 'minimum': 1, 'maximum': 9},
            'tags': {
              'type': 'array',
              'items': {'type': 'string'},
              'minItems': 1,
            },
            'mode': {
              'type': 'string',
              'enum': ['a', 'b'],
            },
            'meta': {
              'type': 'object',
              'additionalProperties': {'type': 'string'},
            },
          },
          'required': ['count'],
          'additionalProperties': false,
        },
        {
          'anyOf': [
            {'type': 'string'},
            {'type': 'integer'},
          ],
          'nullable': true,
        },
      ];
      for (final document in documents) {
        expect(JsonSchema.fromJson(document).toJson(), document);
      }
    });
  });
}
