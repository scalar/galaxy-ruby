# Scalar Galaxy

This library provides convenient access to the Scalar Galaxy REST API from Ruby.

The full API of this library can be found in [api.md](./api.md).

<br />

## Contents

- [Installation](#installation)
- [Usage](#usage)
- [API Reference](./api.md)
- [Authentication](#authentication)
- [File uploads](#file-uploads)
- [Enums](#enums)
- [Errors](#errors)
- [Client Options](#client-options)
- [Request Options](#request-options)
- [Retries and Timeouts](#retries-and-timeouts)
- [Webhooks](#webhooks)
- [Raw responses](#raw-responses)
- [Undocumented requests](#undocumented-requests)
- [Helpers](#helpers)
- [Requirements](#requirements)

<br />

## Installation

Add the gem to your application's `Gemfile`:

```ruby
gem "galaxy-ruby", "~> 0.7.0" # x-release-please-version
```

Or install it directly:

```sh
gem install galaxy-ruby
```

<br />

## Usage

```ruby
require "galaxy-ruby"

client = ScalarGalaxy::Client.new(
  bearer_auth: ENV["BEARER_AUTH"], # defaults to the BEARER_AUTH env var
)

response = client.planets.list({ limit: 10, offset: 0 })

puts response.inspect
```

The examples in the following sections assume a `client` configured as shown above.

See the [API reference](./api.md) for every available operation.

<br />

## Authentication

Pass credentials to the generated client constructor. Environment variables are read automatically when supported by the target runtime.

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `bearer_auth` | `String \| nil` | - | JWT Bearer token authentication Defaults to BEARER_AUTH. |
| `basic_auth_username` | `String \| nil` | - | Basic HTTP authentication Defaults to BASIC_AUTH_USERNAME. |
| `basic_auth_password` | `String \| nil` | - | Basic HTTP authentication Defaults to BASIC_AUTH_PASSWORD. |
| `api_key_header` | `String \| nil` | - | API key request header Defaults to API_KEY_HEADER. |
| `api_key_query` | `String \| nil` | - | API key query parameter Defaults to API_KEY_QUERY. |
| `api_key_cookie` | `String \| nil` | - | API key browser cookie Defaults to API_KEY_COOKIE. |
| `o_auth2` | `String \| nil` | - | OAuth 2.0 authentication Defaults to SCALAR_O_AUTH2. |
| `open_id_connect` | `String \| nil` | - | OpenID Connect Authentication Defaults to SCALAR_OPEN_ID_CONNECT. |

Declared schemes:

- `bearerAuth` bearer token
- `basicAuth` basic authentication
- `apiKeyHeader` API key in header `X-API-Key`
- `apiKeyQuery` API key in query `api_key`
- `apiKeyCookie` API key in cookie `api_key`
- `oAuth2` OAuth2/OpenID Connect
- `openIdConnect` OAuth2/OpenID Connect

<br />

## File uploads

A file parameter takes a `Pathname`, an open `IO` such as `File.open(path, "rb")`, a `StringIO`, or a `String` holding the contents. A `Pathname` or an opened file sends its base name as the part's file name. To set the file name or content type yourself, wrap the contents in `ScalarGalaxy::FilePart.new(contents, filename: "name.txt", content_type: "text/plain")`.

<br />

## Enums

Each enum is a module whose constants name its values, and whose `values` lists them. A string value reads back as a `Symbol`; integer, float and boolean values read back as themselves. For example, `ScalarGalaxy::Models::CelestialBody::Satellite::Type::MOON` is `:moon`, and `ScalarGalaxy::Models::CelestialBody::Satellite::Type.values` lists every value. Pass either the constant or the bare value. A value the module does not list is passed through as given rather than rejected, so a value the API adds later still reads back.

<br />

## Errors

Non-success responses throw generated API errors. Error objects expose status, headers, response body, and request metadata where the target runtime supports it.

```ruby
begin
  response = client.planets.list({ limit: 10, offset: 0 })

  puts response.inspect
rescue ScalarGalaxy::Errors::APIError => error
  puts "#{error.status}: #{error.message}"
  puts error.request_id if error.request_id
  puts error.problem_details if error.problem_details
  raise
end
```

Documented error statuses: `400`, `401`, `403`, `404`, `409`, `422`, `429`.

<br />

## Client Options

Configure the generated client by setting any of these options when you create it.

```ruby
require "galaxy-ruby"

client = ScalarGalaxy::Client.new(
  timeout: 60.0,
  max_retries: 2,
)
```

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `bearer_auth` | `String \| nil` | `ENV["BEARER_AUTH"]` | JWT Bearer token authentication |
| `basic_auth_username` | `String \| nil` | `ENV["BASIC_AUTH_USERNAME"]` | Basic HTTP authentication |
| `basic_auth_password` | `String \| nil` | `ENV["BASIC_AUTH_PASSWORD"]` | Basic HTTP authentication |
| `api_key_header` | `String \| nil` | `ENV["API_KEY_HEADER"]` | API key request header |
| `api_key_query` | `String \| nil` | `ENV["API_KEY_QUERY"]` | API key query parameter |
| `api_key_cookie` | `String \| nil` | `ENV["API_KEY_COOKIE"]` | API key browser cookie |
| `o_auth2` | `String \| nil` | `ENV["SCALAR_O_AUTH2"]` | OAuth 2.0 authentication |
| `open_id_connect` | `String \| nil` | `ENV["SCALAR_OPEN_ID_CONNECT"]` | OpenID Connect Authentication |
| `webhook_secret` | `String \| nil` | `ENV["SCALAR_WEBHOOK_SECRET"]` | Secret used to verify incoming webhook signatures. |
| `environment` | `:production \| :void \| nil` | - | Environment to target; each one maps to a different base URL. |
| `base_url` | `String \| nil` | `ENV["SCALAR_BASE_URL"]` | Override the default API base URL. |
| `max_retries` | `Integer` | `2` | Max number of retries to attempt after a failed retryable request. |
| `timeout` | `Float` | `60.0` | Seconds to wait for a response before timing out. |
| `initial_retry_delay` | `Float` | `0.5` | Base delay, in seconds, for retry backoff: the wait grows with the square of the retry count, so the first retry is sent right away. |
| `max_retry_delay` | `Float` | `8.0` | Upper bound, in seconds, on the delay between retries. |

<br />

## Request Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `idempotency_key` | `String` | - | Idempotency key for one request. This SDK configures no idempotency header, so it is not sent. |
| `extra_query` | `Hash` | - | Additional query parameters for one request. |
| `extra_headers` | `Hash` | - | Additional headers for one request. |
| `extra_body` | `Hash` | - | Additional body fields for one request. |
| `max_retries` | `Integer` | - | Override retry count for one request. |
| `timeout` | `Float` | - | Override timeout for one request. |

<br />

## Retries and Timeouts

Generated clients support request timeouts and retry temporary failures such as network errors, 408, 409, 429, and 5xx responses. Retry delays honor `Retry-After` headers when present. Tune the retry and timeout client options shown above, or override them per request.

<br />

## Webhooks

The webhook helper verifies the signature of each delivery your server receives, then decodes its body into a typed event. Pass it the request body exactly as it arrived, before any JSON parsing, together with the request headers: the signature covers the raw body, so one that was parsed and re-serialized fails verification. A delivery whose signature does not verify is rejected before it is decoded.

```ruby
# `payload` is the raw request body; `headers` holds the request headers.
event = client.webhooks.unwrap(payload, headers: headers)
```

The signing secret comes from the client's `webhook_secret` option, which defaults to the `SCALAR_WEBHOOK_SECRET` environment variable. Pass `key:` to use a different secret for one call.

The same resource also has:

- `client.webhooks.verify_signature(payload: payload, headers: headers)` checks a delivery's signature, and fails when it does not verify.
- `client.webhooks.parse_unsafe(payload)` decodes a body into a typed event without checking its signature. Use it only for a body verified elsewhere, or in tests.

<br />

## Raw responses

To reach the HTTP response itself, call a method through `client.with_raw_response`, or through the `with_raw_response` of the resource it belongs to. It takes the same arguments as the ordinary method and returns a `ScalarGalaxy::Internal::RawResponse` carrying the `status`, the `headers` the server sent, keyed by lowercase name, and the `url` the response came from, after any redirect. That `url` is the URL as sent, so a credential carried in the query string or the base URL is in it; the response's `inspect` masks it. Call `parse` on it for the value the ordinary method returns: a model, a page, a stream, or `nil`. The value is built once; later calls return the same object. For a streaming method, call `parse` and read the stream to the end or `close` it: until then the response holds its connection open.

```ruby
response = client.with_raw_response.planets.list({ limit: 10, offset: 0 })

puts response.status
puts response.url
puts response.headers["content-type"]

result = response.parse

# The same call through the resource's own proxy:
response = client.planets.with_raw_response.list({ limit: 10, offset: 0 })
```

<br />

## Undocumented requests

Every generated method takes `request_options:` with `extra_query`, `extra_headers` and `extra_body`, which add query parameters, headers and body properties the document does not describe. For an endpoint the SDK has no method for, call `client.request` with the HTTP method and a path relative to the base URL, written without a leading `/`, which would resolve it from the host root instead:

```ruby
result = client.request(
  method: :post,
  path: "undocumented/endpoint",
  query: {"dry_run" => "true"},
  body: {name: "value"}
)

puts result.inspect
```

The request goes through the client’s authentication, retries and timeouts like any generated method, and the decoded JSON body comes back as plain hashes and arrays. The `rbi/` and `sig/` signatures do not describe this call, so in a file Sorbet or Steep checks, call it through `T.unsafe(client)` or an untyped binding.

<br />

## Helpers

- Every model is a `BaseModel`: pass a plain hash or a model instance, and read decoded values back as attributes.
- The gem ships `rbi/` and `sig/` trees, so Sorbet and Steep type-check calls into the SDK.

<br />

## Requirements

- Ruby >= 3.2

Powered by Scalar.
