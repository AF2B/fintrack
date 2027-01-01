#!/usr/bin/env bash
# Fills an empty FinTrack with made-up data, always around today, through the site.
#
#   demo.sh <address of the site>
set -euo pipefail

readonly site="$1"
readonly attempts=30
readonly months_of_history=5

today="$(date +%F)"
readonly today
first_of_month="${today%-*}-01"
readonly first_of_month

# Sends a request and prints the answer, or stops telling what was refused.
ask() {
  local method="$1" path="$2" body="${3:-}" answer
  if ! answer="$(curl --fail-with-body --silent --max-time 60 --request "$method" \
    --header 'Content-Type: application/json' ${body:+--data "$body"} "$site/api$path")"; then
    echo "FAIL $method $path: $answer" >&2
    exit 1
  fi
  printf "%s" "$answer"
}

# The month that came some months before this one, as in 2026-12.
month_before() {
  date --date "$first_of_month -$1 month" +%Y-%m
}

# The identifier is the first field of every answer that creates something.
identifier_of() {
  sed --expression 's/.*"id":"\([^"]*\)".*/\1/' <<< "$1"
}

entry() {
  local description="$1" category="$2" direction="$3" cents="$4" date="$5"
  printf '{"description":"%s","category":"%s","direction":"%s","amount_cents":%d,"date":"%s","note":""}' \
    "$description" "$category" "$direction" "$cents" "$date"
}

record() {
  identifier_of "$(ask POST /transactions "$(entry "$@")")"
}

# Records what repeats every month, up to the last day that already came.
monthly() {
  local description="$1" category="$2" direction="$3" cents="$4" day="$5" answer recurring month back
  answer="$(ask POST /recurring "$(printf \
    '{"description":"%s","category":"%s","direction":"%s","amount_cents":%d,"day":%d,"note":""}' "$@")")"
  recurring="$(identifier_of "$answer")"
  for ((back = months_of_history; back >= 0; back--)); do
    month="$(month_before "$back")"
    if [[ "$(printf '%s-%02d' "$month" "$day")" < "$today" ]]; then
      ask POST "/recurring/$recurring/apply?month=$month" > /dev/null
    fi
  done
}

# The last digit of an access key checks the other 43.
access_key() {
  local digits sum=0 weight=2 place rest
  digits="$(printf '3526121122233300018165001%09d1%08d' "$1" "$1")"
  for ((place = ${#digits} - 1; place >= 0; place--)); do
    sum=$((sum + ${digits:place:1} * weight))
    weight=$((weight == 9 ? 2 : weight + 1))
  done
  rest=$((sum % 11))
  echo "$digits$((rest < 2 ? 0 : 11 - rest))"
}

# Records a purchase with its coupon. The prices follow the order of the products.
readonly products=('Café 500g' 'Arroz 1kg' 'Leite 1L' 'Açúcar 1kg' 'Sal 1kg')
coupon_number=0
purchase() {
  local store="$1" date="$2" total=0 items='' place price purchase
  local prices=("${@:3}")
  for place in "${!products[@]}"; do
    price="${prices[place]}"
    total=$((total + price))
    items+="$(printf ',{"description":"%s","code":"%d","quantity_e4":10000,"unit":"UN","unit_price_cents":%d,"total_cents":%d}' \
      "${products[place]}" "$place" "$price" "$price")"
  done
  coupon_number=$((coupon_number + 1))
  purchase="$(record "$store" mercado saida "$total" "$date")"
  ask PUT "/transactions/$purchase/coupon" "$(printf \
    '{"access_key":"%s","store":"%s","date":"%s","total_cents":%d,"items":[%s]}' \
    "$(access_key "$coupon_number")" "$store" "$date" "$total" "${items:1}")"
}

curl --fail --silent --output /dev/null --retry "$attempts" --retry-delay 1 --retry-all-errors "$site/api/months"

ask POST /accounts '{"name":"Banco","initial_cents":150000}' > /dev/null
monthly Salário salario entrada 520000 5
monthly Aluguel moradia saida 150000 10
monthly Internet contas saida 11990 15
monthly Academia saude saida 9900 20

purchase 'Mercado Azul' "$(month_before 4)-12" 2000 500 800 1000 300
purchase 'Mercado Verde' "$(month_before 2)-14" 2400 450 900 1200 290
purchase 'Mercado Azul' "$(month_before 1)-16" 2600 500 880 1100 320

record Cinema lazer saida 6400 "$(month_before 1)-18" > /dev/null
record Padaria alimentacao saida 2350 "$today" > /dev/null

# One entry corrected and one removed, so that there is something to undo.
corrected="$(record Farmácia saude saida 4500 "$today")"
ask PUT "/transactions/$corrected" "$(entry Farmácia saude saida 5400 "$today")"
removed="$(record 'Jantar fora' alimentacao saida 12800 "$today")"
ask DELETE "/transactions/$removed"

ask PUT "/budgets/${today%-*}/alimentacao" '{"limit_cents":60000}'
ask POST /goals "$(printf \
  '{"name":"Viagem","kind":"compra","target_cents":600000,"saved_cents":120000,"monthly_cents":40000,"deadline":"%s"}' \
  "$(date --date "$first_of_month +12 month" +%Y-%m)")" > /dev/null
