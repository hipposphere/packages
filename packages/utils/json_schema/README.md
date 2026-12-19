# json_schema

Typed, const-friendly Dart contracts for a practical subset of JSON Schema.

```dart
import 'package:json_schema/json_schema.dart';

const user = JsonSchema.object(
  id: 'User',
  properties: {'id': JsonSchema.string()},
  required: ['id'],
);
```

To generate a public Dart model, add `@GenerateJsonModel(name: 'User')`
above the schema constant and a generated part directive to the library.
Use `json_schema_gen` 0.2.2 or later with `build_runner`.

Use `JsonSchemaRegistry` to collect addressable schemas and `JsonSchema.ref`
or `JsonSchema.componentRef` to reuse definitions. For Dart model generation,
pair this package with `json_schema_gen`. `JsonSchema` and generated JSON model
objects implement `JsonEncodable`, the shared contract for values exposing a
JSON-friendly `toJson()` representation.

## Custom keywords and string constraints

Every schema kind and factory accepts `extensions`, a map of extra JSON Schema
keywords merged into `toJson()`. Use it for vendor keywords the typed model
does not represent. String schemas also accept `minLength`, `maxLength`, and
`pattern`:

```dart
const subject = JsonSchema.object(
  properties: {
    'patient': JsonSchema.string(
      format: 'resource',
      extensions: {'x-resource': 'Patient', 'x-picker': 'patient'},
    ),
    'note': JsonSchema.string(
      maxLength: 500,
      pattern: r'^\S',
      extensions: {
        'titles': {'de': 'Notiz', 'en': 'Note'},
      },
    ),
  },
);
```

Extensions are written after the schema's own keywords. When an extension key
collides with a keyword the schema emits itself (for example `format` while
`format:` is also set), the schema's keyword wins and an assert fails in debug
mode; release builds drop the extension value. Keys the schema does not emit
are always written, so prefer the typed parameter when one exists.
`copyWith(extensions: ...)` replaces the whole map.

This package does not parse JSON documents into typed schemas. Wrap an existing
map in `JsonSchema.raw` to keep every keyword as is; `json_schema_gen` rebuilds
typed schemas from Dart constants and does not carry `extensions`, `minLength`,
`maxLength`, or `pattern` into generated code yet.

## Discriminated unions and null

`JsonSchema.oneOf` and `JsonSchema.anyOf` accept an OpenAPI
`JsonDiscriminator`. Mapping values are component schema ids and serialize as
`#/components/schemas/...` references:

```dart
const streamLine = JsonSchema.oneOf(
  <JsonSchema>[
    JsonSchema.componentRef('PhaseLine'),
    JsonSchema.componentRef('KeepaliveLine'),
  ],
  id: 'StreamLine',
  discriminator: JsonDiscriminator(
    propertyName: 'type',
    mapping: <String, String>{'phase': 'PhaseLine', 'keepalive': 'KeepaliveLine'},
  ),
);
```

The mapping may be omitted when every branch pins the property to a single
value, for example `'type': JsonSchema.string(enumValues: ['phase'])`.
`JsonDiscriminator.resolveMapping` infers those tags, and
`JsonSchemaRegistry.asMap` completes mappings from the registry's schemas.

`JsonSchema.nullType()` serializes as `{"type": "null"}`. Use it in an `anyOf`
to describe an optional value, including a nullable reference:

```dart
const owner = JsonSchema.anyOf(<JsonSchema>[
  JsonSchema.componentRef('User'),
  JsonSchema.nullType(),
]);
```

## JSON Pointer

`JsonPointer` parses and serializes the RFC 6901 string representation and can
resolve pointers against decoded JSON values:

```dart
final document = <String, Object?>{
  'users': <Object?>[
    <String, Object?>{'name': 'Ada'},
  ],
};
final pointer = JsonPointer('/users/0/name');

print(pointer.read(document)); // Ada
print(pointer.child('first/last')); // /users/0/name/first~1last
```

Use `existsIn` when JSON `null` must be distinguished from a missing location.
The root pointer is available as `JsonPointer.root` or
`const JsonPointer.empty()`. URI fragment identifiers such as `#/users/0` are
not accepted. `JsonPointer.schema` exposes the corresponding JSON Schema for
registries and generated API contracts.

## Schema paths

`JsonSchemaPath` navigates the typed schema tree and converts to a JSON Pointer
into the serialized schema document:

```dart
final path = JsonSchemaPath.root.property('id');
final idSchema = path.read(user);

print(path.toJsonPointer()); // /properties/id
print(path.toUriFragment()); // #/properties/id
```

Paths also support immutable node replacement. `walkJsonSchema` visits the
root and every typed property, item schema, and composition branch.

Every concrete schema provides a subtype-preserving `copyWith`. A `null`
argument keeps the existing value; use a constructor when a nullable field
must be cleared explicitly.
