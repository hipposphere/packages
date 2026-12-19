## 0.2.3

- Add `@GenerateJsonModel` to declare a public model on a top-level schema constant.

## 0.2.2

- Add `JsonObjectSchema.definitions`, serialized under `$defs`, for named
  reusable types.
- Add `JsonReferenceSchema.definition(name)` and `definitionName` for
  `#/$defs/<name>` references.
- Add `JsonSchemaPath.definition`, `JsonSchemaDefinitionStep`, and parsing
  with `JsonSchemaPath.fromJsonPointer` / `fromReference`; `walkJsonSchema`
  visits definitions.
- Add the `JsonSchemaReferences` extension: `resolveReference`, `dereference`
  (cycle-safe), `definitions`, and `referencesTo`.
- Add `JsonSchema.fromJson`, which parses a decoded document into the typed
  model and keeps unknown keywords in `extensions`, so documents round-trip.

## 0.2.1

- Add `extensions` to every `JsonSchema` kind, factory, and `copyWith`: custom
  keywords such as `x-picker` merged into `toJson()`. Keywords the schema emits
  itself win over colliding extension keys, and an assert rejects the collision
  in debug mode.
- Add `minLength`, `maxLength`, and `pattern` to `JsonSchema.string` and
  `JsonStringSchema`, serialized under the JSON Schema keywords of the same
  names.

## 0.2.0

- Add `JsonDiscriminator` for `JsonSchema.oneOf` and `JsonSchema.anyOf`,
  serialized as the OpenAPI `discriminator` keyword with
  `#/components/schemas/...` mapping references. Mappings can be inferred from
  branches that pin the discriminator property to a single enum value, and
  `JsonSchemaRegistry.asMap` completes them from the registry.
- Add `JsonSchema.nullType()` (`JsonNullSchema`), serialized as
  `{"type": "null"}`. Breaking: exhaustive `switch`es over the sealed
  `JsonSchema` hierarchy need a `JsonNullSchema` case.
- Add `FromSchema.unknownVariant` for generated discriminated unions.

## 0.1.5

- Add typed `JsonSchemaPath` traversal, serialized JSON Pointer conversion,
  immutable node replacement, and depth-first schema walking.
- Add subtype-preserving `copyWith` methods to JSON Schema values.

## 0.1.4

- Add an immutable RFC 6901 `JsonPointer`, decoded JSON lookup helpers, and a
  reusable JSON Schema contract.

## 0.1.2

- Add typed JSON Schema `default` annotations for strings, integers, numbers,
  and booleans.

## 0.1.1

- Own the shared `JsonEncodable` contract and implement it on `JsonSchema`.

## 0.1.0

- Extract typed JSON Schema contracts, registries, references, and the portable
  `@FromSchema` annotation from Dart Edge.
