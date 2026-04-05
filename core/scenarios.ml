(** Built-in demo scenarios for Match Circus.

    Each scenario is a self-contained decision problem with typed inputs
    and ordered rules. These demonstrate real-world use cases where
    rule-based decision engines are genuinely useful. *)

open Types

let discount_eligibility : scenario =
  {
    id = "discount";
    name = "Can This Customer Get the Discount?";
    description =
      "A retail loyalty engine. Checks membership tier, cart value, and \
       item categories to determine discount eligibility. Watch how \
       first-match semantics pick the best applicable offer.";
    inputs =
      [
        ("membership_tier", String "gold");
        ("cart_total", Float 142.50);
        ("item_count", Int 5);
        ("has_coupon", Bool true);
        ("categories", List [ String "electronics"; String "books" ]);
      ];
    rules =
      [
        {
          name = "VIP Flash Sale";
          conditions =
            [
              { field = "membership_tier"; op = Eq; expected = String "platinum" };
              { field = "cart_total"; op = Gte; expected = Float 100.0 };
            ];
          match_mode = All;
          outcome = "30% off entire cart";
          explanation =
            "Platinum members with carts over $100 get the top-tier flash sale discount.";
        };
        {
          name = "Gold Member Reward";
          conditions =
            [
              { field = "membership_tier"; op = Eq; expected = String "gold" };
              { field = "cart_total"; op = Gte; expected = Float 75.0 };
              { field = "has_coupon"; op = Eq; expected = Bool true };
            ];
          match_mode = All;
          outcome = "20% off + free shipping";
          explanation =
            "Gold members who bring a coupon and spend $75+ earn a solid \
             discount plus free shipping.";
        };
        {
          name = "Bulk Buyer Bonus";
          conditions =
            [
              { field = "item_count"; op = Gte; expected = Int 10 };
            ];
          match_mode = All;
          outcome = "15% off for bulk order";
          explanation =
            "Buying 10+ items triggers the bulk discount regardless of \
             membership.";
        };
        {
          name = "Electronics Promo";
          conditions =
            [
              { field = "categories"; op = Contains; expected = String "electronics" };
              { field = "cart_total"; op = Gte; expected = Float 50.0 };
            ];
          match_mode = All;
          outcome = "10% off electronics";
          explanation =
            "Any cart with electronics over $50 qualifies for the \
             category promo.";
        };
        {
          name = "No Discount";
          conditions = [];
          match_mode = All;
          outcome = "Standard pricing";
          explanation =
            "No special conditions met — full price applies. (An empty \
             condition list always matches, acting as a catch-all.)";
        };
      ];
  }

let ticket_routing : scenario =
  {
    id = "ticket";
    name = "Where Should This Support Ticket Go?";
    description =
      "A helpdesk routing engine. Examines priority, category, customer \
       plan, and keywords to assign the ticket to the right team. \
       Try changing the priority or category to see the route shift.";
    inputs =
      [
        ("priority", String "high");
        ("category", String "billing");
        ("customer_plan", String "enterprise");
        ("message_length", Int 350);
        ("keywords", List [ String "refund"; String "overcharged" ]);
      ];
    rules =
      [
        {
          name = "Escalation: Enterprise Critical";
          conditions =
            [
              { field = "priority"; op = Eq; expected = String "critical" };
              { field = "customer_plan"; op = Eq; expected = String "enterprise" };
            ];
          match_mode = All;
          outcome = "Route to Senior Engineering + page on-call";
          explanation =
            "Critical issues from enterprise customers get immediate \
             senior attention and an on-call page.";
        };
        {
          name = "Billing Dispute";
          conditions =
            [
              { field = "category"; op = Eq; expected = String "billing" };
              {
                field = "keywords";
                op = Contains;
                expected = String "refund";
              };
            ];
          match_mode = All;
          outcome = "Route to Billing Specialists";
          explanation =
            "Billing tickets mentioning refunds go straight to the \
             specialist queue for faster resolution.";
        };
        {
          name = "High Priority Technical";
          conditions =
            [
              {
                field = "priority";
                op = OneOf;
                expected = List [ String "high"; String "critical" ];
              };
              {
                field = "category";
                op = OneOf;
                expected = List [ String "bug"; String "outage" ];
              };
            ];
          match_mode = All;
          outcome = "Route to Engineering Tier 2";
          explanation =
            "High/critical bugs and outages need engineering attention, \
             not front-line support.";
        };
        {
          name = "Long Message Triage";
          conditions =
            [
              { field = "message_length"; op = Gte; expected = Int 500 };
            ];
          match_mode = All;
          outcome = "Route to Triage Team for summarization";
          explanation =
            "Very long tickets get triaged first so the resolving team \
             gets a concise summary.";
        };
        {
          name = "General Support";
          conditions = [];
          match_mode = All;
          outcome = "Route to General Support Queue";
          explanation =
            "Default catch-all: tickets that don't match a specialized \
             rule land in the general queue.";
        };
      ];
  }

let feature_flag : scenario =
  {
    id = "flag";
    name = "Should This Feature Flag Turn On?";
    description =
      "A feature-flag targeting engine. Evaluates user attributes to \
       decide whether to enable a new feature. This is how gradual \
       rollouts work — tweak the user ID or plan to watch the flag flip.";
    inputs =
      [
        ("user_id", Int 42);
        ("plan", String "pro");
        ("country", String "US");
        ("beta_optin", Bool true);
        ("account_age_days", Int 180);
      ];
    rules =
      [
        {
          name = "Internal Dogfood";
          conditions =
            [
              { field = "user_id"; op = Lt; expected = Int 100 };
              {
                field = "plan";
                op = OneOf;
                expected = List [ String "internal"; String "staff" ];
              };
            ];
          match_mode = All;
          outcome = "Flag ON (internal dogfood)";
          explanation =
            "Internal users (ID < 100) on staff plans always see new \
             features first.";
        };
        {
          name = "Beta Opt-In";
          conditions =
            [
              { field = "beta_optin"; op = Eq; expected = Bool true };
              { field = "account_age_days"; op = Gte; expected = Int 90 };
            ];
          match_mode = All;
          outcome = "Flag ON (beta cohort)";
          explanation =
            "Users who opted into beta AND have accounts older than 90 \
             days get early access. New accounts are excluded to avoid \
             confusion during onboarding.";
        };
        {
          name = "Geo Rollout: US Pro";
          conditions =
            [
              { field = "country"; op = Eq; expected = String "US" };
              { field = "plan"; op = Eq; expected = String "pro" };
            ];
          match_mode = All;
          outcome = "Flag ON (US pro rollout)";
          explanation =
            "Pro-plan users in the US are in the first geographic \
             rollout wave.";
        };
        {
          name = "Gradual Rollout: Even IDs";
          conditions =
            [
              { field = "account_age_days"; op = Gte; expected = Int 365 };
            ];
          match_mode = All;
          outcome = "Flag ON (long-tenured users)";
          explanation =
            "Users with accounts over a year old get the feature as \
             part of the gradual rollout.";
        };
        {
          name = "Flag Off";
          conditions = [];
          match_mode = All;
          outcome = "Flag OFF";
          explanation =
            "No targeting rule matched — the feature stays off for this \
             user. They'll get it in a future rollout wave.";
        };
      ];
  }

let order_review : scenario =
  {
    id = "order";
    name = "Does This Order Need Human Review?";
    description =
      "A fraud/risk review engine for e-commerce. Flags suspicious orders \
       for manual inspection based on amount, shipping destination, \
       payment method, and order history.";
    inputs =
      [
        ("order_total", Float 2499.99);
        ("shipping_country", String "US");
        ("payment_method", String "credit_card");
        ("is_new_customer", Bool false);
        ("previous_orders", Int 12);
        ("items_in_cart", Int 3);
      ];
    rules =
      [
        {
          name = "High-Value Order Alert";
          conditions =
            [
              { field = "order_total"; op = Gte; expected = Float 5000.0 };
            ];
          match_mode = All;
          outcome = "HOLD for manual review";
          explanation =
            "Orders over $5,000 always get a human look — even from \
             trusted customers.";
        };
        {
          name = "New Customer + Large Order";
          conditions =
            [
              { field = "is_new_customer"; op = Eq; expected = Bool true };
              { field = "order_total"; op = Gte; expected = Float 500.0 };
            ];
          match_mode = All;
          outcome = "HOLD for fraud check";
          explanation =
            "First-time buyers placing large orders trigger a fraud \
             review as a precaution.";
        };
        {
          name = "Suspicious Shipping";
          conditions =
            [
              {
                field = "shipping_country";
                op = OneOf;
                expected =
                  List
                    [
                      String "XX";
                      String "YY";
                      String "ZZ";
                    ];
              };
            ];
          match_mode = All;
          outcome = "HOLD for compliance review";
          explanation =
            "Orders shipping to restricted regions need compliance \
             sign-off.";
        };
        {
          name = "Trusted Customer Fast-Track";
          conditions =
            [
              { field = "previous_orders"; op = Gte; expected = Int 5 };
              { field = "order_total"; op = Lt; expected = Float 1000.0 };
            ];
          match_mode = All;
          outcome = "AUTO-APPROVE (trusted)";
          explanation =
            "Repeat customers with 5+ orders and sub-$1000 carts sail \
             through automatically.";
        };
        {
          name = "Standard Processing";
          conditions = [];
          match_mode = All;
          outcome = "APPROVE with standard checks";
          explanation =
            "No risk flags triggered — process with standard automated \
             checks.";
        };
      ];
  }

(** All built-in scenarios, in display order. *)
let all = [ discount_eligibility; ticket_routing; feature_flag; order_review ]

(** Look up a scenario by its [id]. Returns [None] for unknown IDs. *)
let find_by_id (id : string) : scenario option =
  List.find_opt (fun s -> s.id = id) all
