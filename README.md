# Dinerzflow Backend

## OpenAPI Documentation Workflow

This project uses `rspec-openapi` to generate OpenAPI docs from request specs.

### Where things live

- Main OpenAPI spec: `doc/openapi.yaml`
- Generated Variants (Public/Internal): `public/openapi_public.json` and `public/openapi_internal.json`
- Generator Service: `app/services/openapi/schema_variant_generator.rb`

### Generate OpenAPI documentation

To generate the base documentation, run the request specs with the `OPENAPI=1` environment variable:

```bash
OPENAPI=1 mise exec -- bundle exec rspec spec/requests/api/v2
```

### Generate Variants (Public/Internal)

After generating the base spec, run the rake task to create the filtered JSON variants:

```bash
mise exec -- bundle exec rake openapi:variants
```

These variants are what get synced to the documentation repository.

### Rules for Documentation

1. **Keep it clean:** We limit the size of response examples in `spec/rails_helper.rb` to prevent file bloat.
2. **Access Levels:** Use `openapi: { "x-access-level": "public" }` (or `"system_admin"`) in your specs to control which variant an endpoint appears in.

## Recommended PR Checklist

- [ ] Specs pass (`bundle exec rspec`)
- [ ] OpenAPI regenerated (`OPENAPI=1 bundle exec rspec spec/requests/api/v2`)
- [ ] Variants generated (`bundle exec rake openapi:variants`)

## Authentication

Authentication mode documentation has moved to `docs/authentication_modes.md`.
