import 'package:json_schema/json_schema.dart';
import 'package:test/test.dart';

const _ext = <String, Object?>{
  'x-picker': 'patient',
  'titles': <String, String>{'de': 'Titel', 'en': 'Title'},
};

void main() {
  group('extensions', () {
    test('default to empty and add nothing to the output', () {
      const schema = JsonSchema.string();

      expect(schema.extensions, isEmpty);
      expect(schema.toJson(), {'type': 'string'});
    });

    test('serialize on every schema kind', () {
      final cases = <JsonSchema, Map<String, Object?>>{
        const JsonSchema.any(extensions: _ext): {},
        const JsonSchema.object(extensions: _ext): {'type': 'object'},
        const JsonSchema.array(extensions: _ext): {'type': 'array'},
        const JsonSchema.anyOf(<JsonSchema>[JsonSchema.string()], extensions: _ext): {
          'anyOf': [
            {'type': 'string'},
          ],
        },
        const JsonSchema.oneOf(<JsonSchema>[JsonSchema.string()], extensions: _ext): {
          'oneOf': [
            {'type': 'string'},
          ],
        },
        const JsonSchema.allOf(<JsonSchema>[JsonSchema.string()], extensions: _ext): {
          'allOf': [
            {'type': 'string'},
          ],
        },
        const JsonSchema.string(extensions: _ext): {'type': 'string'},
        const JsonSchema.integer(extensions: _ext): {'type': 'integer'},
        const JsonSchema.number(extensions: _ext): {'type': 'number'},
        const JsonSchema.boolean(extensions: _ext): {'type': 'boolean'},
        const JsonSchema.ref('#/x', extensions: _ext): {r'$ref': '#/x'},
        const JsonSchema.componentRef('X', extensions: _ext): {r'$ref': '#/components/schemas/X'},
        const JsonSchema.nullType(extensions: _ext): {'type': 'null'},
        const JsonSchema.raw(<String, Object?>{'type': 'string'}, extensions: _ext): {
          'type': 'string',
        },
      };

      for (final MapEntry(key: schema, value: own) in cases.entries) {
        expect(schema.extensions, _ext, reason: '${schema.runtimeType}');
        expect(schema.toJson(), {...own, ..._ext}, reason: '${schema.runtimeType}');
      }
    });

    test('are written after the schema keywords', () {
      const schema = JsonSchema.string(title: 'Name', extensions: {'x-picker': 'text'});

      expect(schema.toJson().keys, ['title', 'type', 'x-picker']);
    });

    test('serialize on nested object properties and array items', () {
      const schema = JsonSchema.object(
        extensions: {'x-root': true},
        properties: <String, JsonSchema>{
          'patient': JsonSchema.string(format: 'resource', extensions: {'x-resource': 'Patient'}),
          'tags': JsonSchema.array(items: JsonSchema.string(extensions: {'x-picker': 'tag'})),
        },
      );

      expect(schema.toJson(), {
        'type': 'object',
        'properties': {
          'patient': {'type': 'string', 'format': 'resource', 'x-resource': 'Patient'},
          'tags': {
            'type': 'array',
            'items': {'type': 'string', 'x-picker': 'tag'},
          },
        },
        'x-root': true,
      });
    });

    test('may supply keywords the schema does not emit', () {
      const schema = JsonSchema.string(extensions: {'format': 'resource', 'x-resource': 'Patient'});

      expect(schema.toJson(), {'type': 'string', 'format': 'resource', 'x-resource': 'Patient'});
    });

    test('colliding with an emitted keyword fails an assert', () {
      const typed = JsonSchema.string(title: 'Name', extensions: {'title': 'Other'});
      const type = JsonSchema.integer(extensions: {'type': 'string'});
      const raw = JsonSchema.raw(<String, Object?>{'type': 'string'}, extensions: {'type': 'x'});
      const nested = JsonSchema.object(
        properties: <String, JsonSchema>{
          'name': JsonSchema.string(format: 'email', extensions: {'format': 'uri'}),
        },
      );

      for (final schema in <JsonSchema>[typed, type, raw, nested]) {
        expect(
          schema.toJson,
          throwsA(isA<StateError>().having((e) => e.message, 'message', contains('collide'))),
        );
      }
    });

    test('copyWith keeps or replaces extensions', () {
      const schemas = <JsonSchema>[
        JsonSchema.any(extensions: _ext),
        JsonSchema.object(extensions: _ext),
        JsonSchema.array(extensions: _ext),
        JsonSchema.anyOf(<JsonSchema>[], extensions: _ext),
        JsonSchema.oneOf(<JsonSchema>[], extensions: _ext),
        JsonSchema.allOf(<JsonSchema>[], extensions: _ext),
        JsonSchema.string(extensions: _ext),
        JsonSchema.integer(extensions: _ext),
        JsonSchema.number(extensions: _ext),
        JsonSchema.boolean(extensions: _ext),
        JsonSchema.ref('#/x', extensions: _ext),
        JsonSchema.nullType(extensions: _ext),
        JsonSchema.raw(<String, Object?>{}, extensions: _ext),
      ];

      for (final schema in schemas) {
        final kept = schema.copyWith(title: 'T');
        final replaced = schema.copyWith(extensions: const {'x-other': 1});

        expect(kept.runtimeType, schema.runtimeType);
        expect(kept.extensions, _ext, reason: '${schema.runtimeType}');
        expect(replaced.extensions, {'x-other': 1}, reason: '${schema.runtimeType}');
        expect(replaced.toJson()['x-other'], 1, reason: '${schema.runtimeType}');
        expect(replaced.toJson().containsKey('x-picker'), isFalse);
      }
    });

    test('survive schema path replacement', () {
      const schema = JsonSchema.object(
        extensions: {'x-root': true},
        properties: <String, JsonSchema>{'name': JsonSchema.string()},
      );

      final updated = JsonSchemaPath.root
          .property('name')
          .replace(schema, const JsonSchema.string(extensions: {'x-picker': 'text'}));

      expect(updated?.toJson(), {
        'type': 'object',
        'properties': {
          'name': {'type': 'string', 'x-picker': 'text'},
        },
        'x-root': true,
      });
    });
  });

  group('string constraints', () {
    test('serialize minLength, maxLength and pattern', () {
      const schema = JsonSchema.string(minLength: 1, maxLength: 64, pattern: r'^[a-z]+$');

      expect(schema, isA<JsonStringSchema>());
      final string = schema as JsonStringSchema;
      expect(string.minLength, 1);
      expect(string.maxLength, 64);
      expect(string.pattern, r'^[a-z]+$');
      expect(schema.toJson(), {
        'type': 'string',
        'minLength': 1,
        'maxLength': 64,
        'pattern': r'^[a-z]+$',
      });
    });

    test('are omitted when unset', () {
      expect(const JsonSchema.string(format: 'uuid').toJson(), {
        'type': 'string',
        'format': 'uuid',
      });
    });

    test('copyWith keeps or replaces them', () {
      const schema = JsonStringSchema(minLength: 1, maxLength: 10, pattern: 'a');

      final kept = schema.copyWith(title: 'T');
      final replaced = schema.copyWith(minLength: 2, maxLength: 3, pattern: 'b');

      expect((kept.minLength, kept.maxLength, kept.pattern), (1, 10, 'a'));
      expect((replaced.minLength, replaced.maxLength, replaced.pattern), (2, 3, 'b'));
    });

    test('collide with extensions of the same name', () {
      const schema = JsonSchema.string(maxLength: 3, extensions: {'maxLength': 4});

      expect(schema.toJson, throwsStateError);
    });

    test('reject invalid bounds in debug mode', () {
      expect(() => JsonStringSchema(minLength: -1), throwsA(isA<AssertionError>()));
      expect(() => JsonStringSchema(maxLength: -1), throwsA(isA<AssertionError>()));
      expect(() => JsonStringSchema(minLength: 5, maxLength: 4), throwsA(isA<AssertionError>()));
    });
  });
}
