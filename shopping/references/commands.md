# Shopping — Command Reference

Full per-command reference for the `shopping` skill. Read this when constructing a command, validating flags, or interpreting an error response. The skill's `SKILL.md` contains trigger logic and conversation flow; this file contains command-level detail.

## `shop:search` — Search Products

Searches for products via the configured provider (currently Amazon via SerpAPI) and returns results with provider and external identifier.

```
kpass shop:search --query <QUERY> --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Search query | `--query` | Yes | From user's request | Non-empty string describing the product |
| Max results | `--max-results` | No | Default: 5 | Integer 1–20 |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "query": "usb c cable",
  "source": "serpapi",
  "items": [
    {
      "provider": "amazon",
      "external_identifier": "B01GGKZ2SC",
      "title": "Amazon Basics USB-C Cable, 6 Foot, White",
      "link": "https://www.amazon.com/dp/B01GGKZ2SC",
      "price": "$5.85",
      "rating": 4.5,
      "reviews": 54800,
      "thumbnail": "https://m.media-amazon.com/images/I/61c0UMl3MPL._AC_UY218_.jpg"
    }
  ],
  "_version": "1",
  "status": "success",
  "hint": "Found 5 products for 'usb c cable'.",
  "next_command": "kpass shop:cart add --provider amazon --external-id B01GGKZ2SC --output json"
}
```

**Key fields:**
- `items[].provider` — The product provider (e.g., `"amazon"`). Pass this to `shop:cart add`.
- `items[].external_identifier` — The provider-specific product ID (e.g., ASIN for Amazon). Pass this to `shop:cart add`.
- `items[].price` — Display price string (e.g., `"$5.85"`).
- `items[].rating` — Star rating (e.g., `4.5`).
- `items[].reviews` — Number of reviews.

### Error Output — Search Failed (exit code 1)

The SerpAPI request failed. Retry after a brief pause.

### What to Do After This Command

Present the results to the user using the display card below. Number them clearly so the user can say "add number 2" or "I want the Anker one". Do NOT invent products not in the search results.

**MANDATORY display card — you MUST show this after every search:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔍 Search Results — "{query}"

{for each item, numbered:}
  {i}. {title}
     💲 {price}  ⭐ {rating} ({reviews} reviews)
     🏷️  ID: {external_identifier}

Reply with a number to add to cart.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

| Placeholder | Source |
|---|---|
| `{query}` | From JSON field `query` |
| `{i}` | Sequential number starting at 1 |
| `{title}` | From `items[i].title` — truncate to ~80 chars if very long |
| `{price}` | From `items[i].price` |
| `{rating}` | From `items[i].rating` |
| `{reviews}` | From `items[i].reviews` — format with commas (e.g., `54,800`) |
| `{external_identifier}` | From `items[i].external_identifier` |

**Example rendered card:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔍 Search Results — "usb c cable"

  1. Amazon Basics USB-C Cable, 6 Foot, White
     💲 $5.85  ⭐ 4.5 (54,800 reviews)
     🏷️  ID: B01GGKZ2SC

  2. LISEN USB C to USB C Cable, 5-Pack
     💲 $8.99  ⭐ 4.6 (13,800 reviews)
     🏷️  ID: B0CFQ5T5F6

  3. Anker USB C to USB C Cable (6 FT, 2Pack)
     💲 $9.99  ⭐ 4.7 (79,300 reviews)
     🏷️  ID: B088NRLMPV

Reply with a number to add to cart.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

## `shop:cart add` — Add Item to Cart

Adds a product to the cart. Only requires the provider and external identifier — the backend automatically fetches the product title, price, link, and thumbnail from the provider.

```
kpass shop:cart add --provider <PROVIDER> --external-id <ID> --output json
```

Use the `provider` and `external_identifier` values exactly as returned from `shop:search`.

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Provider | `--provider` | Yes | From search results `provider` field — pass through exactly as returned | Do not hardcode or guess |
| External ID | `--external-id` | Yes | From search results `external_identifier` field — pass through exactly as returned | Do not hardcode or guess |
| Quantity | `--quantity` | No | Default: 1 | Positive integer |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

Returns the updated cart (same shape as `shop:cart view`).

### Error Output — Product Not Found (exit code 1)

The backend could not fetch product details from the provider. Verify the external ID is correct.

### What to Do After This Command

Confirm to the user what was added. Show the updated cart using the cart display card.

**MANDATORY display card:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Added to Cart

  {title}
  💲 {price}  ×{quantity}

Cart now has {item_count} item(s).
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

| Placeholder | Source |
|---|---|
| `{title}` | From the matching item in `items[]` in the response |
| `{price}` | From the matching item's `price` field |
| `{quantity}` | From the matching item's `quantity` field |
| `{item_count}` | From `item_count` in the response |

---

## `shop:cart view` — View Cart

Returns the current cart contents.

```
kpass shop:cart view --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "items": [
    {
      "provider": "amazon",
      "external_identifier": "B0CXYYWL6G",
      "product_locator": "amazon:B0CXYYWL6G",
      "title": "Maxwell House Coffee 27.5oz",
      "link": "https://www.amazon.com/dp/B0CXYYWL6G",
      "price": "$12.49",
      "thumbnail": "https://...",
      "quantity": 1
    }
  ],
  "item_count": 1,
  "payment": {
    "chain": "base",
    "currency": "USDC"
  },
  "estimate": {
    "items_subtotal": "12.49",
    "estimated_tax": "1.25",
    "estimated_shipping": "5.99",
    "provider_fee": "1.00",
    "estimated_total": "20.73",
    "charged_up_front": "25.73",
    "tax_rate_bps": 1000,
    "max_total": "24.73",
    "ceiling_applied": false,
    "below_estimate": false,
    "note": ""
  },
  "_version": "1",
  "status": "success",
  "hint": "Cart has 1 item(s).",
  "next_command": ""
}
```

**`estimate` — every money number the user sees.** The backend prices the order. You copy these values and never compute, round or re-derive one. Amounts are plain USD decimal strings with no `$`, so print the `$` yourself.

- `items_subtotal` — the items, before tax and shipping.
- `estimated_tax` / `estimated_shipping` — what the retailer is expected to add. `tax_rate_bps` is the tax rate in basis points (`1000` = 10%), there to explain the tax line if the user asks. It is not an input for you to multiply by: `estimated_tax` is already the number to show.
- `provider_fee` — the provider's fee ($1.00).
- `estimated_total` — items plus estimated tax, estimated shipping and fee. An estimate: the retailer sets the real tax and shipping.
- `charged_up_front` — what the wallet is charged when the order is sent. The only charge figure to show the user, and the number the session budget comes from.
- `max_total` — the provider's price cap, which **excludes** the $1 fee. Never show it as the user's limit or as the charge. It is not the `--max-total` you passed either: the flag is a ceiling on the whole charge, so this field reads a dollar lower.
- `ceiling_applied` — true only when a `--max-total` ceiling actually **lowered** the charge, which is when the ceiling minus the $1 fee sits under the default cap. A ceiling above that is accepted and changes nothing, and comes back false.
- `below_estimate` — true when the charge is below `estimated_total`, so the order will likely fail and be refunded. The Order Summary card adds a warning line for it (see the `shop:checkout` Pre-Checkout Checklist).
- `note` — text to show under the card, as written, when it is set.

**No `estimate` in the reply** means an older backend: show "Estimate unavailable" with the items subtotal, and no tax, shipping or total line. Add the subtotal up yourself as each item's price × **quantity**, parsed from the `$X.XX` strings, and show `see cart` if any price will not parse. Never invent a tax or shipping number.

### What to Do After This Command

Display the cart card. If the cart is empty, tell the user and suggest searching for products.

**MANDATORY display card:**

When cart has items:
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🛒 Shopping Cart ({item_count} item(s))

{for each item, numbered:}
  {i}. {title}
     💲 {price}  ×{quantity}
     🏷️  {provider}:{external_identifier}

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

When cart is empty:
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🛒 Shopping Cart

  Your cart is empty.
  Search for products with: shop:search --query "..."
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

## `shop:cart remove` — Remove Item from Cart

Removes an item by provider and external identifier.

```
kpass shop:cart remove --provider <PROVIDER> --external-id <ID> --output json
```

Use the `provider` and `external_identifier` values from `shop:cart view`.

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Provider | `--provider` | Yes | From cart item's `provider` field — pass through exactly | Must match an item in cart |
| External ID | `--external-id` | Yes | From cart item's `external_identifier` field — pass through exactly | Must match an item in cart |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

Returns the updated cart.

### What to Do After This Command

Show the updated cart using the cart display card.

---

## `shop:cart clear` — Clear Cart

Removes all items from the cart.

```
kpass shop:cart clear --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

Returns an empty cart.

---

## `shop:shipping view` — View Shipping Profile

Returns the user's shipping profile with a list of missing required fields.

```
kpass shop:shipping view --output json
```

### Success Output (exit code 0)

```json
{
  "name": "Jane Doe",
  "email": "jane@example.com",
  "line1": "456 Oak Ave",
  "line2": "",
  "city": "Austin",
  "state": "TX",
  "postal_code": "78701",
  "country": "US",
  "missing": [],
  "complete": true,
  "_version": "1",
  "status": "success",
  "hint": "Shipping profile is complete.",
  "next_command": ""
}
```

**Key fields:**
- `complete` — `true` if all required fields are filled. `false` if any are missing.
- `missing` — Array of missing field names (e.g., `["email", "line1", "city"]`). Empty when complete.

### What to Do After This Command

If `complete` is `true`: show the profile card and confirm with the user.
If `complete` is `false`: list the `missing` fields and ask the user to provide them. Then call `shop:shipping update`.

**MANDATORY display card:**

When complete:
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Shipping Profile ✅

  👤 {name}
  📧 {email}
  🏠 {line1}
     {line2}
     {city}, {state} {postal_code}
     {country}
  📞 {phone}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

When incomplete:
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Shipping Profile ⚠️  Incomplete

  Missing: {missing fields, comma-separated}

  Please provide:
  {for each missing field:}
  - {field name}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Omit `{line2}` from the card if it is empty.

---

## `shop:shipping update` — Update Shipping Profile

Merges provided fields into the shipping profile. Only pass fields that need updating — omitted fields are left unchanged.

```
kpass shop:shipping update --name <NAME> --email <EMAIL> --line1 <ADDR> --city <CITY> --state <STATE> --postal <ZIP> --phone <PHONE> --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Full name | `--name` | No* | Ask user | Non-empty string |
| Email | `--email` | No* | Ask user | Valid email address |
| Address line 1 | `--line1` | No* | Ask user | Non-empty string |
| Address line 2 | `--line2` | No | Ask user | Optional |
| City | `--city` | No* | Ask user | Non-empty string |
| State/Province | `--state` | No* | Ask user | Non-empty string |
| Postal/ZIP code | `--postal` | No* | Ask user | Non-empty string |
| Country code | `--country` | No | Default: `US` | 2-letter country code |
| Phone number | `--phone` | No* | Ask user | Digits, e.g. `2065550100`. Required by the retailer. |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

*Required if listed in `missing` from `shop:shipping view`. `--name` must be a first **and** last name — `missing` reports `name (first and last name)` otherwise.

### Success Output (exit code 0)

Returns the updated shipping profile (same shape as `shop:shipping view`).

### What to Do After This Command

Show the updated shipping profile card. If now complete, proceed toward checkout.

---

## `shop:checkout` — Place Order

Executes the checkout flow: validates cart and shipping, creates order, signs and broadcasts payment.

**Timeout:** This command has a **5-minute timeout**. Checkout asks the provider for a payment challenge, signs an x402 payment from the user's wallet and submits the order in one round trip. It usually completes within a minute. The CLI shows a progress spinner with elapsed time in non-JSON mode. Do NOT treat a slow response as a failure — wait for the full timeout before giving up.

**CRITICAL PREREQUISITES:**
1. Cart must not be empty.
2. Shipping profile must be complete.
3. Agent must have an active spending session with sufficient budget to cover `estimate.charged_up_front` from `shop:cart view`, not just the cart subtotal.

**CRITICAL: NEVER call this unless the user has explicitly confirmed the purchase.**

```
kpass shop:checkout --confirmed --output json
```

The CLI automatically resolves the session ID from the agent config (`current_session_id`, set when a session is approved). You do not need to pass `--session-id` explicitly unless overriding.

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Confirmed | `--confirmed` | Yes | User must explicitly say "confirm", "buy now", "place order" | Must be present |
| Session ID | `--session-id` | No | Auto-resolved from agent config. Only pass to override. | Must be an active session with sufficient budget |
| Max total | `--max-total` | No | Only when the user names a ceiling ("don't spend more than $20") | USD amount at least the items subtotal **plus the $1 provider fee**, e.g. `25.99` on a $24.99 cart. The user's ceiling on the **whole charge**, that fee included. Below that the backend refuses it with `shop_max_total_invalid` and charges nothing. The reply carries a re-priced `estimate` — show that, never the number you passed. |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Pre-Checkout Checklist

Before calling checkout, you MUST do ALL of the following in order:

1. **Cart is not empty** — run `shop:cart view`. Its `estimate` object holds every money number the confirmation card shows. Copy them; never compute a cap, a charge or a total yourself. One order holds at most 10 distinct items from one store.
2. **Shipping is complete** — run `shop:shipping view` and check `complete: true` (phone and a first+last name are required).
3. **Show confirmation dialog** — display the order summary card below and ask for explicit confirmation. Do NOT proceed without a "yes".
4. **Active spending session** — if none exists, use the **`request-session`** skill with `--separate` (the account allowance never pays checkouts; `estimate.charged_up_front` is the budget source, and the `form-session-delegation` skill's Path B turns it into the session's limits, no 402 preflight needed — feed Path B that number and ignore any cap formula it still names, because the backend no longer uses one), or bind an existing one with the **`attach-session`** skill. A session whose per-tx limit is below `estimate.charged_up_front` fails with `session_rule_exceeded`. Sessions are protocol-agnostic and settlement-token-agnostic — there is no `assets` allowlist field — but a session locks to the first asset it settles in: an **unlocked** session, or one already **locked to the checkout's settlement asset** (`payment.currency` from `shop:cart view`), with sufficient remaining budget can be reused; a session locked to a different asset fails with `session_asset_forbidden` and needs a fresh session.

**MANDATORY — You MUST show this confirmation card before calling checkout. No exceptions:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 Order Summary — Please Confirm

🛒 Cart:
{for each item, numbered:}
  {i}. {title}
     💲 {price}  ×{quantity}

📦 Ship to:
  {name}
  {line1}
  {city}, {state} {postal_code}, {country}

💰 Items:               ${estimate.items_subtotal}
🧾 Estimated tax:       ${estimate.estimated_tax}
🚚 Estimated shipping:  ${estimate.estimated_shipping}
➕ Provider fee:        ${estimate.provider_fee}
💵 Estimated total:     ${estimate.estimated_total}  (estimate; the retailer sets the real tax and shipping)
🔒 Charged up front:    ${estimate.charged_up_front}  (what you don't owe comes back to your wallet)
💳 Payment: {currency} on {chain}

⚠️  Do you want to place this order?
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

| Placeholder | Source |
|---|---|
| Cart items | From `shop:cart view` response `items[]` |
| Shipping fields | From `shop:shipping view` response |
| `{chain}` | From `shop:cart view` response field `payment.chain` |
| `{currency}` | From `shop:cart view` response field `payment.currency` |
| Every money line | From `shop:cart view` response `estimate.*`, the field named on the line. Plain decimal strings with no `$`, so print the `$`. Copy the value; never compute, round or re-derive it. |
| `estimate.max_total` | Not shown. It is the provider's price cap without the $1 fee, so showing it as the user's limit or as the charge misstates both. |

**When `estimate.below_estimate` is true**, add this line directly above the question, in kpass's own words, both amounts filled from the same `estimate`:

```
Warning: your limit ${estimate.charged_up_front} is below the estimated total ${estimate.estimated_total}; the order will likely fail and be refunded.
```

No field carries that sentence — you fill it, and you print it exactly as written. `below_estimate` is only ever true when the user set the ceiling, so "your limit" is always right; never re-word the line.

**When `estimate.note` is set**, print it under the card as written. If it already carries the same warning as the line above, print the warning once.

**When the user named a ceiling** (`--max-total`), the card still shows the cart view's own numbers: `shop:cart view` takes no ceiling argument, so it cannot know about one. Say the ceiling in the same breath as the charge line — "and I'll cap the charge at $20.00, as you asked" — and treat checkout's reply as the figure that counts. That reply carries a re-priced `estimate`: show its `charged_up_front` with the receipt, and when it differs from the number the user approved, give both. `ceiling_applied` is true only when the ceiling actually lowered the charge, which is when the ceiling minus the $1 fee sits under the default cap. A ceiling above that changes nothing and comes back false, charging the default: a $60 limit on a $24.99 cart still charges $41.17. Its `below_estimate` is true when the ceiling sits under the estimated total, so relay the warning line there too, before you start the wait.

**When the reply carries no `estimate`** (an older backend), keep the cart, shipping and payment blocks, show `💰 Items:` as the sum of each item's price × **quantity**, parsed from the `$X.XX` strings, and `see cart` instead of a number if any price will not parse. Print `Estimate unavailable` in place of the tax, shipping, total and charge lines, and tell the user the charge is not known up front. Never invent a tax, a total or a charge.

That path also leaves no backend figure to size the session from. Ask the user what ceiling they want, pass it as `--max-total`, and size the session from that. On the receipt, `total_amount` is the only charge figure such a reply carries: quote it as it stands, `$` included, without adding one, and say the breakdown was unavailable.

**Only after the user responds with "yes", "confirm", "place order", or equivalent, proceed to create a session (if needed) and call `shop:checkout`.**

**Session budget:** The checkout deducts `estimate.charged_up_front` from the session's spending budget, so size the session from that number and nothing else. If the payment fails (e.g., insufficient balance, provider rejection), the reservation is released and the budget is restored. The provider's later refund goes to the wallet, not back into the session budget. You do not need to manage the budget manually.

### Success Output (exit code 0)

```json
{
  "order_id": "ord_abc123",
  "provider": "zinc",
  "provider_order_id": "550e8400-e29b-41d4-a716-446655440000",
  "order_status": "pending",
  "destination_tx_hash": "0xdeadbeef...",
  "total_amount": "$25.73",
  "max_total": "24.73",
  "charged_amount": "25730000",
  "currency": "usdc",
  "chain": "base",
  "destination_chain": "base",
  "estimate": {
    "items_subtotal": "12.49",
    "estimated_tax": "1.25",
    "estimated_shipping": "5.99",
    "provider_fee": "1.00",
    "estimated_total": "20.73",
    "charged_up_front": "25.73",
    "tax_rate_bps": 1000,
    "max_total": "24.73",
    "ceiling_applied": false,
    "below_estimate": false,
    "note": ""
  },
  "_version": "1",
  "status": "success",
  "hint": "Order sent to the retailer. Order ID: ord_abc123.",
  "next_command": "kpass session updates --wait --payment-id ord_abc123 --output json"
}
```

**Note:** Exit 0 means the payment was sent, **not** that the retailer accepted the order. `next_command` is the wait that learns the outcome — run it (see "After Checkout" below).

`estimate` is the same object `shop:cart view` returns, re-priced when you passed `--max-total`; `estimate.charged_up_front` is the charge to quote the user. The envelope `status` field (`"success"`) is the CLI status. `order_status` is the order's own state: `pending` (provider is placing it with the retailer), `completed` (placed, with the real total known and the difference refunded), `failed`/`refunded` (full refund by the provider). `charged_amount` is the up-front charge in USDC base units (6 decimals). `total_amount` carries that same charge while the order is `pending` and switches to the retailer's real total once it completes, so it answers two different questions depending on when you read it — quote `estimate.charged_up_front` for the charge and `actual_total` from `shop:order status` for the real total, and leave `total_amount` to older replies that carry neither. `crossmint_order_id` only appears on orders placed before the provider switch.

### Error Output — Cart Empty (exit code 2, `error_code: "cart_empty"`)

```json
{"_version": "1", "status": "error", "error": "cart is empty", "error_code": "cart_empty", "hint": "Cart is empty. Add items before checking out. Run 'kpass shop:cart add' to add items.", "next_command": ""}
```
Recovery: Add items to cart first.

### Error Output — Shipping Incomplete (exit code 2, `error_code: "shipping_incomplete"`)

```json
{"_version": "1", "status": "error", "error": "shipping profile is incomplete", "error_code": "shipping_incomplete", "hint": "Shipping profile is incomplete. Run 'kpass shop:shipping view --output json' to see missing fields, then update with 'kpass shop:shipping update'.", "next_command": ""}
```
Recovery: Run `shop:shipping view` to see missing fields, then `shop:shipping update`.

### Error Output — Checkout Not Confirmed (exit code 2, `error_code: "checkout_not_confirmed"`)

```json
{"_version": "1", "status": "error", "error": "checkout not confirmed by user", "error_code": "checkout_not_confirmed", "hint": "Checkout was not confirmed. Include --confirmed flag to proceed with checkout.", "next_command": ""}
```
Recovery: You called checkout without `--confirmed`. The `--confirmed` flag is required.

### Error Output — No Active Session (exit code 2)

```json
{"status": "error", "error": "No active session."}
```
Recovery: Create a spending session first using the **`request-session`** skill with `estimate.charged_up_front` as the budget source.

### Error Output — No Session Private Key (exit code 3)

```json
{"status": "error", "error": "No session private key found."}
```
Recovery: The session is missing its signing credentials. Re-create and approve a session with `kpass session create`.

### Error Output — Signature Verification Failed (exit code 3)

```json
{"status": "error", "error": "signature verification failed"}
```
Recovery: The session credentials don't match what the server expects. Re-create and approve a session with `kpass session create`.

### Error Output — Session Budget Exceeded (exit code 6, `error_code: "session_total_exceeded"`)

```json
{"_version": "1", "status": "error", "error": "payment amount exceeds max_total_amount", "error_code": "session_total_exceeded", "hint": "This spending session is used up. Stop and tell the user. Do not switch on your own: a new separate session (create --separate --preview first) or paying from the account allowance (--use-allowance) needs their yes.", "next_command": ""}
```
Recovery: The checkout session's budget is too small for `estimate.charged_up_front` (not the bare subtotal). Stop and put the CLI's `user_message` in your reply. A new checkout session needs the user's yes: **`request-session`** with `--separate` (preview first), sized per Path B of **`form-session-delegation`**. The account allowance never pays checkouts.

### Error Output — Per-Transaction Limit Exceeded (exit code 6, `error_code: "session_rule_exceeded"`)

```json
{"_version": "1", "status": "error", "error": "payment amount exceeds max_amount_per_tx", "error_code": "session_rule_exceeded", "hint": "Payment amount exceeds the session's per-transaction limit. Tell the user. A new separate session with a higher per-call limit needs their yes: run create with --separate --preview first.", "next_command": ""}
```
Recovery: `estimate.charged_up_front` exceeds the session's per-transaction limit. Tell the user. A new checkout session with a higher per-call limit needs their yes: **`request-session`** with `--separate` (preview first), sized per Path B of **`form-session-delegation`**.

### Error Output — Wallet Not Found (exit code 4)

```json
{"status": "error", "error": "user wallet not found"}
```
Recovery: The user's wallet has not been provisioned. This usually means authentication is incomplete. Re-run login.

### Error Output — Insufficient Balance (exit code 6, `error_code: "insufficient_balance"`)

```json
{"_version": "1", "status": "error", "error": "user Kite balance is insufficient", "error_code": "insufficient_balance", "hint": "Wallet balance is insufficient for this payment. Fund the wallet or reduce the payment amount.", "next_command": ""}
```
Recovery: The user's wallet does not have enough of the payment currency. Check `payment.chain` and `payment.currency` from `shop:cart view` to know which chain and currency are needed. Use the **`wallet-send`** skill to check balance, and fund the wallet before retrying.

### Error Output — Payment Cap Exceeded (exit code 6, `error_code: "payment_cap_exceeded"`)

```json
{"_version": "1", "status": "error", "error": "payment amount exceeds per-transaction cap", "error_code": "payment_cap_exceeded", "hint": "Payment amount exceeds the per-transaction cap. Try a smaller amount or contact support for higher limits.", "next_command": ""}
```
Recovery: The cart total exceeds the system's per-transaction cap. Try splitting the order into smaller purchases or contact support.

### Error Output — Service Temporarily Unavailable (exit code 1)

The payment service may be temporarily paused or unavailable. The CLI will return exit code 1 with a message like `"treasury relay is paused"` or `"too many undercollected payments, relay paused until resolved"`. Recovery: Wait and retry after a few minutes. This is a transient infrastructure issue.

### Error Output — Order Rejected by Provider (exit code 2, `error_code: "checkout_rejected_by_merchant"`)

```json
{"_version": "1", "status": "error", "error": "checkout rejected by merchant: The shipping address failed validation", "error_code": "checkout_rejected_by_merchant", "hint": "", "next_command": ""}
```
Recovery: Nothing was charged. Read `error`: fix the shipping profile (address/phone), remove an item the provider cannot order, or lower the quantity, then retry.

### Error Output — Cart Limits (exit code 2, `error_code: "shop_cart_too_large"` / `"shop_cart_mixed_retailers"`)

Recovery: One order holds at most 10 distinct items from a single store. Remove items or split into two checkouts.

### Error Output — Invalid Max Total (exit code 2, `error_code: "shop_max_total_invalid"`)

Recovery: nothing was charged. `--max-total` must be a USD amount of at least the items subtotal **plus the $1 provider fee** — a ceiling that cannot cover the items is refused. Relay the error message, then ask the user for a limit of at least subtotal + $1.00, or to drop the limit. Do not re-send the same number, and do not raise it only to the subtotal: that is still too low.

### Error Output — Provider Payment Not Settleable (exit code 1, HTTP 502, `error_code: "shop_provider_quote_mismatch"` / `"shop_provider_no_settleable_rail"` / `"shop_provider_payment_rejected"`)

Recovery: No money moved. Retry once after a minute. If it persists, tell the user the checkout provider cannot be paid right now and stop.

### Error Output — Outcome Unknown (exit code 1, `error_code: "shop_checkout_in_flight"`)

```json
{"_version": "1", "status": "error", "error": "checkout outcome unknown; check order list before retrying: ...", "error_code": "shop_checkout_in_flight", "hint": "", "next_command": "kpass shop:order list --output json"}
```
Recovery: the payment was sent but the provider's answer was lost. Checkout writes the order row **before** it pays, and this error marks that row `failed` with no `provider_order_id`, so the newest entry is Passport's own marker for the lost answer, not a provider outcome. Waiting on it returns nothing, because the poller skips rows that have no provider order id. Run `kpass shop:order list --output json`, read the **first** entry (the list is newest first), and check `created_at` is from the last few minutes and its `items` match the cart, so you know it is this attempt. Then:

| First entry | What it means | What to do |
|---|---|---|
| `failed`, **no** `provider_order_id` | The payment's outcome is unknown. This is the marker row. | Retry the **exact same** checkout: `kpass shop:checkout --confirmed` with the same session, the same cart and prices, and the same `--max-total` or none. That re-presents the same idempotency key, so Zinc answers with the existing order if the first payment landed, and places it once if it did not. Never change the cart or the ceiling first: that changes the key, which is a second order and a second charge. |
| Has a `provider_order_id`, any state | The provider did record the order. | Do not retry. Wait on it: `kpass session updates --wait --payment-id <order_id> --output json`. |
| `pending`, no `provider_order_id` | The CLI gave up while the backend was still working. | Do not retry. Re-check the list after a minute. |
| Nothing from this attempt | Nothing was recorded. | Retry the exact same checkout, as in the first row. |

### Error Output — Payment Provider Timeout (exit code 1)

The CLI has a 5-minute timeout for checkout. If it still times out, the payment may have been sent but the provider's answer was not received in time. Check `shop:order list` to see if the order was recorded, and `kpass activity` to see the payment attempt status. Recover it exactly as `shop_checkout_in_flight` above: read the newest `shop:order list` entry and follow that table. A retry is safe only when it is the identical checkout, with the same session, the same cart and prices, and the same `--max-total` or none, because that is what keeps the idempotency key the same. An entry that already carries a `provider_order_id` means wait on it rather than retry.

### What to Do After This Command

**MANDATORY display card:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📨 Order Sent to the Retailer

📦 Order ID:          {order_id}
🧾 Provider Order:    {provider_order_id}
🔒 Charged up front:  ${estimate.charged_up_front} {currency} on {chain}  (what you don't owe comes back to your wallet)
🔗 Tx Hash:           {tx_hash}
📋 Status:            {order_status}

Track with: kpass shop:order status --order-id {order_id} --output json
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

| Placeholder | Source |
|---|---|
| `{order_id}` | From JSON field `order_id` |
| `{provider_order_id}` | From JSON field `provider_order_id` (fall back to `crossmint_order_id` on older orders) |
| `${estimate.charged_up_front}` | From JSON field `estimate.charged_up_front` — the one charge figure. Do not show `max_total`: it is the cap without the $1 fee. |
| `{currency}` | From JSON field `currency` — uppercase (e.g., `USDC`) |
| `{chain}` | From JSON field `chain` |
| `{tx_hash}` | From JSON field `destination_tx_hash` (or `tx_hash` when present) |
| `{order_status}` | From JSON field `order_status` |
| `{total_amount}` | Fallback only, when the reply carries no `estimate`: it is then the one charge figure such a reply has. Quote it and say the breakdown was unavailable. It arrives with its own `$`, unlike `estimate.*`, so print it bare and drop the template's `$` on that line, or the card reads `$$25.73`. Never use it when `estimate` is present. |

### After Checkout — Wait for the Retailer's Answer

Checkout returns when the payment is sent, before the retailer has decided. Until you wait, the user does not learn whether the order was placed, why it failed, or whether a refund arrived.

1. **Say what happened**, using `estimate.charged_up_front` as the amount: "Order sent to the retailer; $25.73 was charged up front. I'll tell you when it's placed or if it fails, and when any refund is confirmed."
2. **Run the reply's `next_command`.** It is the wait, with the order id as the payment id. Pass the id through a single-quoted shell variable, as with every dynamic value:
   ```bash
   ORDER_ID='<order_id from the checkout reply, single-quoted, unmodified>'
   kpass session updates --wait --payment-id "$ORDER_ID" --output json
   ```
3. **Relay every `updates[]` entry's `user_message` verbatim** — they carry the plain failure reason, the price warning with both amounts, the refund due, and each confirmed refund with its amount and full tx hash. The reply's own top-level `user_message` repeats the latest entry, so do not print it twice. Do not summarise, re-word or round them, and never add a number of your own.
4. **Keep waiting until `status` is `decided`.** `still_held` means the retailer has not decided yet, and **it is not an error**: that reply exits non-zero (7, `payment_result_pending`) and still carries a `user_message` to relay and a `next_command` to run. Exit 7 with `payment_result_pending` means keep waiting, never a failure to report and stop on. On any *other* non-zero exit (a bad order id, for example), stop the wait: relay what the reply carries, tell the user `shop:order status --order-id <id>` is the fallback view, and still never retry `shop:checkout`. A refund confirms on-chain about 20 minutes after it arrives on Base, so expect several rounds. The one way out short of `decided` is an empty `next_command`: there is nothing further to wait on, so give the user the last `user_message` and tell them `shop:order status` will show the outcome once it lands.
5. **Never retry `shop:checkout` while waiting.** The payment is already sent, so a retry buys a second charge. The wait is the only follow-up.

`updates[]` entries are `{order_id, event_id, kind, final, user_message}`. `user_message` is the only field to put in front of the user. **Your exit condition is `status: "decided"`, not `final`.** Keep running `next_command` until the reply says `decided`; kpass ends the wait on a final entry of a kind it knows, so the two agree, and `status` is the one you read.

Which entry carries `final` follows what is still owed. A failed or cancelled order is never final: `shop_order_failed` and `shop_order_cancelled` always arrive `final: false`, because the money is still coming back. A placed order is final only when nothing is owed back, so a placed order with a refund due is not final either. In both of those cases the wait stays open until the refund confirms, and the refund-confirmed entry that leaves **nothing** still due is the final one. A refund that confirms with money still owed is itself `final: false`, which is what its " $X is still due." tail tells you. So a failed order's story ends on its last refund, not on its failure, and stopping at the failure leaves the user never told their money came back. The on-demand view of the same facts is `shop:order status`.

---

## `shop:order status` — Check Order Status

Fetches the latest order status, refreshing from the payment provider if the order is not yet completed.

```
kpass shop:order status --order-id <ID> --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Order ID | `--order-id` | Yes | From checkout response `order_id` | Non-empty string |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "order_id": "ord_abc123",
  "provider": "zinc",
  "provider_order_id": "550e8400-e29b-41d4-a716-446655440000",
  "order_status": "completed",
  "payment_status": "settled",
  "destination_tx_hash": "0xdeadbeef...",
  "total_amount": "$21.49",
  "charged_amount": "25730000",
  "charged": "$25.73",
  "estimated_total": "$20.73",
  "actual_total": "$21.49",
  "price_warning": "The real total $21.49 (incl. $1.00 fee) is higher than the $20.73 estimated total shown before checkout.",
  "failure_message": "",
  "failure_reason": "",
  "refund_due": "$4.24",
  "refund_due_raw": "4240000",
  "refund_unconfirmed": "$0.00",
  "refund_unconfirmed_raw": "0",
  "refunded_confirmed": "$4.24",
  "refunded_confirmed_raw": "4240000",
  "refunds": [{"amount": "4240000", "tx_hash": "0x9f2c4e7a1b8d3f60c5a29e74bb10d8f3c6e5a4921d7b0fe38c21a4d6b9e07f51", "block": 24318077, "state": "confirmed", "link_source": "provider_reference", "chain_id": 8453}],
  "merchant_order_ids": ["113-1234567-1234567"],
  "refund_details": {"status": "completed", "amount": "4240000", "currency": "usdc", "chain": "base"},
  "currency": "usdc",
  "chain": "base",
  "_version": "1",
  "status": "success",
  "hint": "Order ord_abc123: completed",
  "next_command": ""
}
```

**Read the order state from `order_status`, never from `status`** — the envelope's `status` is the CLI result (`"success"`) and shadows the backend's order field. `order_status` values: `pending` (being placed), `completed` (placed with the retailer — `merchant_order_ids` is the retailer's order number and `refunded_confirmed` the difference already back in the wallet), `failed` (`failure_message` gives the plain reason and `failure_reason` the provider code, e.g. `max_price_exceeded`, `out_of_stock`; the whole charge is refunded), `refunded` (cancelled by the retailer; full refund). `payment_status`: `charged` → `settled` | `refunded`.

**Refunds and the real total.** This is the on-demand view of what the post-checkout wait relays. Give the user kpass's own text and never work a refund out yourself.

- **These USD fields already carry their `$`** (`charged`, `estimated_total`, `actual_total`, `total_amount`, `refund_due`, `refund_unconfirmed`, `refunded_confirmed`). Print them as they stand; adding another `$` gives `$$21.49`. The `*_raw` companions and `charged_amount` are base-unit integers instead. This is the opposite of `estimate.*` on cart view and checkout, which are plain decimals the card adds a `$` to. There is no `max_total` here: that one lives on `estimate`.
- `charged` is what was charged up front; `actual_total` is the retailer's real total, once known. Leave the real total out of the card until it is set.
- `price_warning` is set when the real total came out above the estimate the user approved. Tell the user both amounts exactly as it states them.
- `failure_message` is the plain reason the order failed. Give it as written; do not translate the provider code (`max_price_exceeded`, `out_of_stock`) yourself.
- `refund_due` is the whole amount the provider owes back, confirmed or not. `refund_unconfirmed` is the part still confirming, and `refunded_confirmed` the part already confirmed on-chain. While anything is unconfirmed, relay it as `Refund due: $X (not yet confirmed)` and say so in those words.
- `refunded_confirmed` is the only money the user actually has back. `refunds[]` entries carry `{amount, tx_hash, block, state, link_source, chain_id}`, `state` being `confirmed` or `confirming`. Report only the `confirmed` entries as refunds, each with its full hash; a `confirming` entry is still on its way. `amount` is in USDC base units (6 decimals), so prefer kpass's own text lines (`Refund confirmed: $X USDC is back in your wallet on base (tx 0x…).` from the session updates, `Nothing kept: $X came back.` from this command) over doing the division.
- Never call a refund done, complete or back in the wallet before kpass shows it confirmed. A confirmation takes about 20 minutes on Base after the refund arrives. `refund_details.status: "completed"` is the legacy field and says the provider issued the refund, **not** that it is confirmed on-chain — read `refunded_confirmed` for that.

**Note:** This endpoint does NOT include delivery status. For delivery tracking, use `shop:order delivery`.

### Error Output — Order Not Found (exit code 4)

Check the order ID is correct.

### What to Do After This Command

**MANDATORY display card:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Order Status

  📋 Order:      {order_id}
  📋 Status:     {order_status}
  💳 Payment:    {payment_status}
  💰 Charged:    {charged}
  🧾 Real total: {actual_total}
  ↩️  Refund:     {refunded_confirmed} confirmed, tx {tx_hash of the confirmed refunds[] entry}
  🔗 Tx Hash:    {tx_hash}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Card rules, in order:

- Leave out `🧾 Real total` until `actual_total` is set, and `↩️  Refund` when no refund is due or confirmed.
- Every amount on this card comes from a field that already carries its `$`, so the template has no `$` of its own. Writing one gives `$$25.73`.
- While `refund_unconfirmed` is above zero, the refund line reads `Refund due: {refund_due} (not yet confirmed)`. Only `refunded_confirmed` gets the amount-and-tx form shown above, with the **full** hash, never a truncated one, and only from a `refunds[]` entry whose `state` is `confirmed`. `refunded_confirmed` is the **total** across every confirmed entry, so print it once: with exactly one confirmed entry use the form above, and with more than one print `↩️ Refund: {refunded_confirmed} confirmed` on its own line and list each confirmed entry's full `tx_hash` beneath it, with no per-line amount. Never repeat the total against each hash, and never divide `refunds[].amount` — it is in base units.
- When `price_warning` is set, add it under the card as written, with both amounts.
- When `failure_message` is set, add it under the card as written.

If the user asks about delivery or tracking, use `shop:order delivery` instead.

---

## `shop:order delivery` — Check Delivery Status

Fetches the latest delivery status from the checkout provider. Unlike `shop:order status` (which uses cached data for completed orders), this always makes a live API call to get real-time delivery and tracking info.

```
kpass shop:order delivery --order-id <ID> --output json
```

### Arguments

| Argument | Flag | Required | Source | Validation |
|----------|------|----------|--------|------------|
| Order ID | `--order-id` | Yes | From checkout response `order_id` | Non-empty string |
| Output format | `--output json` | Yes | Always pass | Literal value `json` |

### Success Output (exit code 0)

```json
{
  "order_id": "ord_abc123",
  "provider": "zinc",
  "provider_order_id": "550e8400-e29b-41d4-a716-446655440000",
  "delivery_status": "in_transit",
  "tracking_number": "1Z999AA10123456784",
  "carrier": "ups",
  "estimated_delivery_min": "2026-10-28",
  "estimated_delivery_max": "2026-10-28",
  "recipient": {"physical_address": {"name": "Alice Test", "line1": "123 Test St", "city": "Seattle", "state_or_region": "WA", "postal_code": "98101", "country": "US"}},
  "_version": "1",
  "status": "success",
  "hint": "Order ord_abc123 delivery: in_transit",
  "next_command": ""
}
```

**Key fields:**
- `delivery_status` — Current delivery state: `processing` (order still being placed), `awaiting_shipment` (placed, no tracking yet), then the carrier states `pending`, `in_transit`, `delivered`; `failed` / `cancelled` when the order did not go through; `unknown` if the provider returned nothing.
- `tracking_number` — Carrier tracking number (may be empty if not yet shipped).
- `tracking_url` — URL to track the shipment (may be empty).
- `carrier` — Shipping carrier name (may be empty).
- `estimated_delivery_min` / `estimated_delivery_max` — Estimated delivery date (may be empty).

### What to Do After This Command

**MANDATORY display card:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🚚 Delivery Status

  📋 Order:     {order_id}
  📦 Status:    {delivery_status}
  🏢 Carrier:   {carrier}
  🔢 Tracking:  {tracking_number}
  🔗 Track URL: {tracking_url}
  📅 ETA:       {estimated_delivery_min}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Omit lines where the value is empty (e.g., if no tracking number yet, don't show the Tracking line).

---

## `shop:order list` — List All Orders

Returns all orders for the user, newest first.

```
kpass shop:order list --output json
```

### Success Output (exit code 0)

```json
{
  "orders": [
    {
      "order_id": "ord_abc123",
      "provider_order_id": "550e8400-e29b-41d4-a716-446655440000",
      "order_status": "completed",
      "payment_status": "settled",
      "created_at": "2026-11-29T13:41:08Z",
      "items": [{"product_locator": "amazon:B0CXYYWL6G", "title": "Maxwell House Coffee 27.5oz", "price": "$12.49", "quantity": 1}],
      "item_count": 1,
      "charged": "$25.73",
      "total_amount": "$21.49",
      "failure_reason": "",
      "failure_message": "",
      "refund_due": "$4.24",
      "refund_unconfirmed": "$0.00",
      "refunded_confirmed": "$4.24",
      "currency": "usdc",
      "chain": "base"
    }
  ],
  "_version": "1",
  "status": "success",
  "hint": "Found 1 order(s).",
  "next_command": ""
}
```

Each entry is a full order-status object, so it carries the same fields and the same `$`-prefixed amounts as `shop:order status`. **The list is newest first**, and `provider_order_id` is omitted entirely when the order has none, which is what the `shop_checkout_in_flight` recovery turns on. `created_at` and `items` are how you tell the newest entry is the attempt you just made.
