# payforge

Stripe client for the Blood programming language.

payforge creates and lists products and prices, creates and retrieves Checkout Sessions, creates, retrieves and deactivates Payment Links, and verifies Stripe webhook signatures with replay protection.

> **Not for production payments.** Blood 0.0.29 is pre-alpha. Its cryptography and TLS stacks are unaudited. Do not send live payment traffic or live API keys through this package. Use Stripe test mode only, and treat every HTTPS call as experimental.

Independent project by Njølstad Digital. Not affiliated with or endorsed by Anomaly. Blood is named only to describe compatibility or subject matter.

This project is also not affiliated with or endorsed by Stripe.

## What works

- Form encoding for nested Stripe parameters, including arrays such as `line_items[0][price]`
- Injected `Transport` service so tests never open a network socket
- Native HTTPS transport on `http` with AWS-LC TLS (`tls.awslc`)
- Idempotency keys on writes, configurable `Stripe-Version`, timeouts, and bounded retries
- Retries only for `GET` requests or writes that reuse the same idempotency key
- Typed errors for Stripe API errors, transport failures, and invalid JSON
- Secret redaction in error text
- Test-mode keys by default; live keys require `Client.with_live`
- Webhook verification over the raw body: parse `Stripe-Signature`, accept multiple `v1` signatures, HMAC-SHA256 through `crypto.Crypto`, constant-time compare, five-minute default tolerance
- Native HMAC through AWS-LC (`crypto.awslc`)
- `HostVerify` service for Workers and other WASM hosts that must supply signature checks themselves

## Install

Pin Blood 0.0.29. From a Blood workspace:

```blood
Dep { name: "payforge", source: .Git { url: "https://github.com/jnjolstad/payforge", tag: "v0.1.0", path: "payforge" } }
```

Until a tag exists, depend on this repository after checkout and run `blood pkg lock`.

Compiler pin used by this repository: `toolchain: "0.0.29"`.

## Quick start

The example below compiles as `examples/quickstart`. It uses a fixture key and a fake transport. It does not call Stripe.

```blood
namespace quickstart

const FIXTURE_TEST_KEY: str = "sk_test_payforge_fixture"

const PRODUCT_JSON: str = "{\"id\":\"prod_NWjs8kKbJWmuuc\",\"object\":\"product\",\"active\":true,\"created\":1678833149,\"default_price\":null,\"description\":null,\"livemode\":false,\"name\":\"Gold Plan\"}"

pub fn main() -> u8 needs { std.sys.Stdio } {
    provide { payforge.Transport.Fake([payforge.json_response(200, PRODUCT_JSON)]) } {
        try {
            let client = payforge.Client.new(FIXTURE_TEST_KEY)?
            let product = client.create_product(payforge.ProductCreate { name: "Gold Plan" }, .Some("quickstart-1"))?
            std.sys.Stdio.write_out("${product.id} ${product.name}\n")?
            0
        } catch {
            payforge.Error.Config { message } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.Config { message }))
                1
            }
            payforge.Error.InvalidInput { message } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.InvalidInput { message }))
                1
            }
            payforge.Error.Stripe { status, kind, code, message, param } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.Stripe { status, kind, code, message, param }))
                1
            }
            payforge.Error.Transport { message } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.Transport { message }))
                1
            }
            payforge.Error.InvalidJson { message } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.InvalidJson { message }))
                1
            }
            payforge.Error.Webhook { message } => {
                std.sys.Stdio.eprintln(payforge.Error.describe(.Webhook { message }))
                1
            }
            std.sys.IoError { .. } => 1
        }
    }
}
```

```sh
blood run quickstart.main
```

Recorded JSON in tests comes from Stripe's public API examples for products, prices, Checkout Sessions and Payment Links.

## Configuration

| Setting | Default | Meaning |
| --- | --- | --- |
| API key | caller or `STRIPE_SECRET_KEY` | `sk_test_` / `rk_test_` accepted. Live keys need `Client.with_live`. |
| `api_version` | `2026-12-16.endive` | Sent as `Stripe-Version`. |
| `timeout_ms` | `15000` | Native transport connect, headers, idle and total timeout. |
| `max_retries` | `2` | Extra attempts after the first try. |
| Webhook tolerance | `300` seconds | Reject timestamps outside this window. Tolerance `0` rejects every timestamp. |

Environment variables used by the CLI:

- `STRIPE_SECRET_KEY` (required for `checkout`; test keys only)
- `PRICE_ID`, `SUCCESS_URL`, `CANCEL_URL` if the matching flags are omitted

```sh
blood build cli.main -o ./dist/payforge-cli
export STRIPE_SECRET_KEY=sk_test_...
./dist/payforge-cli checkout --price price_... --success https://example.com/success --cancel https://example.com/cancel
```

The CLI refuses live keys. CI never calls Stripe.

Native programs that talk to Stripe must provide:

```blood
provide {
    std.sys.Host
    std.tasks.PoolTasks
    crypto.awslc.Sys
    crypto.awslc.Live
    tls.awslc.Sys
    tls.awslc.Live
    http.DnsLookup
    http.Client.Live
    payforge.Transport.Native(move payforge.STRIPE_API_BASE)
} { ... }
```

Webhook verification on native targets needs `crypto.awslc`. Do not wire `crypto.Unaudited` for payment or webhook traffic.

WASM and Workers builds should inject `Transport` and `HostVerify`. Host-provided verification must use the platform HMAC, not a pure-Blood crypto fallback.

## Tests

```sh
blood check
blood test
blood lint
sh scripts/build.sh
```

Tests use a fake transport and recorded Stripe responses. They make no live network calls.

## Limitations

- Blood 0.0.29, including AWS-LC TLS/HMAC bindings used here, is pre-alpha and unaudited. This package is not suitable for production payments.
- The typed API covers products and prices (create and list), Checkout Sessions (create and retrieve), and Payment Links (create, retrieve and deactivate). Other Stripe resources are out of scope.
- Retries are bounded and immediate. Callers that need backoff should wrap the client.
- The example CLI creates Checkout Sessions in Stripe test mode only and is not run against the network in CI.
- WASM hosts must provide their own HTTPS transport and webhook verification.

## Licence

MIT. See [LICENSE](LICENSE).
