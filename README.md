# Dinerzflow Backend

## Swagger Spec Workflow

This project uses `rswag` to generate OpenAPI docs from request specs.

### Where things live

- Swagger config: `spec/swagger_helper.rb`
- Shared schemas/components: `spec/swagger/v1/schemas.rb`
- API specs used for generation: `spec/integration/**/*_spec.rb`
- Generated OpenAPI file: `swagger/v1/swagger.yaml`

### Run spec tests

Run all specs:

```bash
bundle exec rspec
```

Run only integration specs:

```bash
bundle exec rspec spec/integration
```

Run a single spec file:

```bash
bundle exec rspec spec/integration/authentication_spec.rb
```

### Generate Swagger/OpenAPI file

```bash
bundle exec rake rswag:specs:swaggerize
```

This command reads request specs and writes `swagger/v1/swagger.yaml`.

## Adding New Request/Input Schemas

`rswag` does not auto-create reusable input components under `components.schemas`.
To keep docs reproducible and consistent:

1. Add input schema in `spec/swagger/v1/schemas.rb`
2. Reference it from specs with `$ref`
3. Regenerate docs with `bundle exec rake rswag:specs:swaggerize`

Example reference in a spec:

```ruby
parameter name: :user, in: :body, schema: { '$ref' => '#/components/schemas/login_input' }
```

## Recommended PR Checklist

- [ ] Specs pass (`bundle exec rspec`)
- [ ] Swagger regenerated (`bundle exec rake rswag:specs:swaggerize`)
- [ ] Updated `swagger/v1/swagger.yaml` committed

## Authentication

Authentication mode documentation has moved to `docs/authentication_modes.md`.
