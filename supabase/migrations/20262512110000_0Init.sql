BEGIN;

-- A unified and complete database initialisation migration

CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA pg_catalog;
-- CREATE EXTENSION IF NOT EXISTS pg_crypto WITH SCHEMA pg_catalog;

SET row_security = off;

--
--Types / enums
--
CREATE TYPE "public"."beneficiary_enum" AS ENUM (
    'pending',
    'active',
    'inactive',
    'banned',
    'merged'
);

CREATE TYPE "public"."gender_enum" AS ENUM (
    'male',
    'female',
    'undefined'
);

CREATE TYPE "public"."age_enum" AS ENUM (
    'le24',
    '25-34',
    '35-44',
    '45-54',
    '55-64',
    'ge65'
);

CREATE TYPE "public"."contact_pref_key_enum" AS ENUM (
    'infant',
    'allergies',
    'vegetarian',
    'hallal',
    'no_cooking',
    'no_freezer',
    'gluten_free'
);

CREATE TYPE "public"."notification_type_enum" AS ENUM (
    'alert',
    'dm',
    'task',
    'calendar',
    'referral',
    'ref_decision',
    'system'
);

CREATE TYPE "public"."org_type_enum" AS ENUM (
    'government',
    'ngo',
    'faith_based'
);

CREATE TYPE "public"."role_enum" AS ENUM (
    'admin',
    'head',
    'manager',
    'referrer',
    'branch_manager',
    'specialist',
    'associate',
    'pending'
);

-- CREATE TYPE "public"."user_status_enum" AS ENUM (
--     'active',
--     'inactive',
--     'suspended'
-- );

CREATE TYPE "public"."allotment_type_enum" AS ENUM (
    'referral',
    'drop_in'
);

CREATE TYPE "public"."user_setting_enum" AS ENUM (
    'dark_mode',
    'notification_email',
    'notification_tasks',
    'notification_calendar',
    'two_FA'
);

CREATE TYPE "public"."entity_setting_enum" AS ENUM (
    'referrer_request',
    'contact_notify',
    'contact_approve',
    'contact_ban'
);

CREATE TYPE "public"."division_setting_enum" AS ENUM (
    'fee',
    'allotment_weeks',
    'exclusion_weeks',
    'frequency'
);

--
--Tables
--


CREATE TABLE IF NOT EXISTS "public"."audit_logs" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid",
    "action" "text" NOT NULL,
    "table_name" "text" NOT NULL,
    "record_id" "uuid",
    "old_values" "jsonb" DEFAULT '{}'::"jsonb",
    "new_values" "jsonb" DEFAULT '{}'::"jsonb",
    "created_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."holding_user" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "user_id" uuid NOT NULL,
    "full_name" text NOT NULL,
    "email" text NOT NULL,
    "phone" text,
    "role" text NOT NULL,
    "country_id" uuid NOT NULL,
    "region_id" uuid NOT NULL,
    "entity_id" uuid NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."holding_entity" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "country_id" uuid NOT NULL,
    "region_id" uuid NOT NULL,
    "name" text NOT NULL,
    "code" text,
    "head_id" uuid,
    "is_referrer" boolean,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."user_profiles" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid",
    "full_name" "text" NOT NULL,
    "email" "text",
    "phone" "text",
    "role" "public"."role_enum" DEFAULT 'branch_manager'::"public"."role_enum" NOT NULL,
    "division_id" "uuid",
    "region_id" "uuid",
    "entity_id" "uuid",
    "manager_id" "uuid",
    -- "status" "public"."user_status_enum" DEFAULT 'active'::"public"."user_status_enum" NOT NULL,
    "is_active" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."contacts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "email" "text",
    "gender" public.gender_enum,
    "age_bracket" public.age_enum,
    "phone" "text",
    "street_address" "text",
    "postcode" "text",
    "region_id" "uuid", 
    "adults_count" "numeric" DEFAULT NULL,
    "children_gt16" "numeric" DEFAULT NULL,
    "children_lt16" "numeric" DEFAULT NULL,
    "infant" boolean DEFAULT NULL,
    "allergies" boolean DEFAULT NULL,
    "vegetarian" boolean DEFAULT NULL,
    "hallal" boolean DEFAULT NULL,
    "notes" "text",
    "owner_id" "uuid",
    "updated_by" "uuid",
    "status" "public"."beneficiary_enum" DEFAULT 'inactive'::"public"."beneficiary_enum" NOT NULL,
    "delayed_days" numeric DEFAULT 7,
    "duration_request" integer DEFAULT NULL,
    "created_at" timestamp with time zone DEFAULT now(),
    "created_by" "uuid",
    "updated_at" timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "public"."contacts_days" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "contact_id" uuid NOT NULL,
    "day_of_week" integer CHECK ("day_of_week" BETWEEN 0 AND 6),
    "is_available" boolean NOT NULL DEFAULT TRUE,
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."contacts_notes" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "contact_id" "uuid" NOT NULL,
    "note" "text",
    "is_sensitive" boolean,
    "is_pinned" boolean,
    "created_at" timestamp with time zone DEFAULT now(),
    "created_by" "uuid",
    "updated_at" timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    "updated_by" "uuid"
);

CREATE TABLE IF NOT EXISTS "public"."divisions" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "code" "text",
    "description" "text",
    "manager_id" "uuid",
    "head_id" "uuid",
    "entity_id" "uuid", 
    "street_address" "text", 
    "postcode" "text",
    "region_id" "uuid",
    "is_active" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."entities" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "country_id" "uuid",
    "name" "text" NOT NULL,
    "code" "text",
    "is_active" boolean DEFAULT true NOT NULL,
    "is_referrer" boolean DEFAULT false NOT NULL, --@ CREATE TABLE entities_linked - join referrers to food banks and foodbanks to eachother 
    "head_id" uuid,
    "created_by" "uuid",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."calendar" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "entry_type" "text" NOT NULL,
    "subject" "text",
    "location" "text",
    "notes" "text",
    "status" "text",
    "scheduled_at" timestamp with time zone,
    "created_by" "uuid",
    "beneficiary_id" "uuid",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "due_at" timestamp with time zone,
    "pic_id" "uuid"
);

CREATE TABLE IF NOT EXISTS "public"."notifications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "calendar_id" "uuid",
    "contact_id" "uuid",
    "org_role" "text",
    "type" "public"."notification_type_enum" NOT NULL,
    "title" "text",
    "message" "text" DEFAULT '',
    "link" "text",
    "meta" "jsonb" DEFAULT '{}'::"jsonb",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."notifications_user" (
    "id" "uuid" DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
    "notification_id" "uuid", -- REFERENCES public.notifications(id) ON DELETE CASCADE,
    "user_id" "uuid", -- REFERENCES public.user_profiles(user_id) ON DELETE CASCADE,
    "is_read" boolean NOT NULL DEFAULT false,
    "read_at" timestamptz NULL,
    "created_at" timestamptz DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."organisations" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "org_type" "public"."org_type_enum" DEFAULT 'ngo'::"public"."org_type_enum" NOT NULL,
    "service" "text",
    "address" "jsonb",
    "region_id" "uuid",
    "website" "text",
    "phone" "text",
    "email" "text",
    "notes" "text",
    "approval_status" "text" DEFAULT 'approved'::"text",
    "is_active" boolean DEFAULT true NOT NULL,
    "created_by" "uuid",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."countries" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "name" "text" NOT NULL,
    "code" "text" NOT NULL,
    "currency_symbol" "text",
    "is_active" boolean DEFAULT true NOT NULL,
    "created_by" "uuid",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."regions" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "country_id" "uuid", 
    "name" "text" NOT NULL,
    "code" "text",
    "is_active" boolean DEFAULT true NOT NULL,
    "created_by" "uuid",
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS "public"."system_settings" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "setting_key" "text" NOT NULL,
    "setting_value" "text", --@revised from jsonb --@set enum to align with types
    "updated_by" "uuid",
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."user_settings" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "setting_key" "user_setting_enum" NOT NULL,
    "setting_value" "text", 
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."entity_settings" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "entity_id" "uuid" NOT NULL,
    "division_id" "uuid",
    "setting_key" "entity_setting_enum" NOT NULL, 
    "setting_value" "text", 
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."division_settings" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "division_id" "uuid" NOT NULL,
    "setting_key" "division_setting_enum" NOT NULL,
    "setting_value" "text", 
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."division_open" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "division_id" uuid NOT NULL,
    "day_of_week" integer CHECK ("day_of_week" BETWEEN 0 AND 6),
    "is_open" boolean NOT NULL DEFAULT TRUE,
    "open_time" time,
    "close_time" time
);

CREATE TABLE IF NOT EXISTS "public"."division_closed" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "division_id" "uuid" NOT NULL,
    "date" timestamp with time zone, 
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."contacts_referrer" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "contact_id" "uuid", --@NOT NULL
    "referrer_id" "uuid", --@NOT NULL
    "division_id" "uuid",
    "first_referred_by" "uuid", 
    "approved_at" timestamp with time zone,
    "approved_by" "uuid",
    "message" "text",
    "created_at" timestamp with time zone DEFAULT now(), 
    "updated_at" timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS "public"."referrer_rating" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "referrer_id" "uuid" NOT NULL,
    "contact_id" "uuid" NOT NULL,
    "rate_screening" numeric,
    "rate_support" numeric,
    "rate_inform" numeric,
    "rate_enumeration" numeric,
    "note" "text",
    "created_by" "uuid",
    "created_at" timestamp with time zone DEFAULT now(),
    "updated_at" timestamp with time zone DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "public"."contacts_allotment" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "contact_id" "uuid" NOT NULL,
    "division_id" "uuid",
    "date" date NOT NULL,
    "time" TIME NOT NULL,
    "visit_num" "numeric", --(e.g. first week receiving food = 1, second week = 2. Discretionary is NULL)
    "attended" boolean NOT NULL DEFAULT false,
    "serving" boolean NOT NULL DEFAULT false,
    "served" boolean NOT NULL DEFAULT false, 
    "type" "public"."allotment_type_enum" NOT NULL, -- referred or drop_in
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL
);




--
--VIEWS
--

CREATE OR REPLACE VIEW "public"."v_audit_log_complete" with (security_invoker = on) AS
 SELECT "al"."id",
    "al"."user_id",
    "al"."action" AS "action_type",
    "al"."table_name",
    "al"."record_id",
    "al"."old_values",
    "al"."new_values",
    NULL::"jsonb" AS "metadata",
    NULL::"text" AS "ip_address",
    NULL::"text" AS "user_agent",
    "al"."created_at",
    NULL::"text" AS "session_id",
    "up"."full_name" AS "user_name",
    ("up"."role")::"text" AS "user_role",
    "up"."entity_id",
    NULL::"text" AS "entity_name"
   FROM ("public"."audit_logs" "al"
     LEFT JOIN "public"."user_profiles" "up" ON (("up"."user_id" = "al"."user_id")))
  ORDER BY "al"."created_at" DESC;

CREATE OR REPLACE VIEW public.contacts_queue with (security_invoker = off) AS
SELECT
  c.id,
  c.name,
  c.email,
  c.gender,
  c.age_bracket,
  c.phone,
  c.street_address,
  c.postcode,
  c.region_id,
  c.adults_count  AS adults,
  c.children_gt16,
  c.children_lt16,
  c.infant,
  c.allergies,
  c.vegetarian,
  c.hallal,
  c.status,
  c.delayed_days,
  c.duration_request,
  c.updated_by   AS user_id,
  c.owner_id,
  c.notes,
  c.created_at,
  MAX(ca.date) AS attended_at   
FROM public.contacts c
JOIN public.contacts_allotment ca
  ON ca.contact_id = c.id
WHERE   
  ca.date = now()::date        
  AND ca.attended = TRUE          
  AND ca.serving  = FALSE         
  AND ca.served   = FALSE          
  AND ca.date IS NOT NULL  
GROUP BY
    c.id,
    c.name,
    c.email, 
    c.gender,
    c.age_bracket,
    c.phone,
    c.street_address,
    c.postcode,
    c.region_id,
    c.adults_count,
    c.children_gt16,
    c.children_lt16,
    c.infant,
    c.allergies,
    c.vegetarian,
    c.hallal,
    c.status,
    c.delayed_days,
    c.duration_request,
    c.updated_by,
    c.owner_id,
    c.notes,
    c.created_at
;   

-- CREATE VIEW "public"."user_notifications" with (security_invoker = on) AS
-- SELECT n.id,
--        n.org_role,
--        n.type,
--        n.title,
--        n.message,
--        n.link,
--        n.meta,
--        n.created_at,
--        nu.is_read
-- FROM   public.notifications n
-- JOIN   public.notifications_user nu
--   ON   n.id = nu.notification_id
-- WHERE  nu.user_id = auth.uid();


--
--Primary keys
--

ALTER TABLE ONLY "public"."audit_logs"
    ADD CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_pkey" PRIMARY KEY ("user_id"); 

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_email_key" UNIQUE ("email");

ALTER TABLE ONLY "public"."entities"
    ADD CONSTRAINT "entities_pkey" PRIMARY KEY ("id"); 

ALTER TABLE "public"."holding_user" 
    ADD CONSTRAINT "holding_user_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."holding_entity" 
    ADD CONSTRAINT "holding_entity_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."divisions"
    ADD CONSTRAINT "divisions_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."contacts"
    ADD CONSTRAINT "contacts_pkey" PRIMARY KEY ("id");

CREATE UNIQUE INDEX "uq_contacts_email"
    ON "public"."contacts"("email")
    WHERE "email" IS NOT NULL;

CREATE UNIQUE INDEX "uq_contacts_phone"
    ON "public"."contacts"("phone")
    WHERE "phone" IS NOT NULL;

CREATE UNIQUE INDEX "uq_contacts_name_address_postcode"    
  ON "public"."contacts"("name", "street_address", "postcode")   
  WHERE "street_address" IS NOT NULL AND "postcode" IS NOT NULL;

-- ALTER TABLE "public"."contacts" 
--   ADD CONSTRAINT "uq_contacts" UNIQUE ("name", "phone");

ALTER TABLE ONLY "public"."contacts_notes"
    ADD CONSTRAINT "contacts_notes_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."referrer_rating"
  ADD CONSTRAINT "referrer_rating_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."referrer_rating"
  ADD CONSTRAINT "uq_referrer_rating" UNIQUE ("referrer_id", "contact_id", "created_by");  

ALTER TABLE ONLY "public"."contacts_referrer"
    ADD CONSTRAINT "contacts_referrer_pkey" PRIMARY KEY ("id");    

ALTER TABLE ONLY "public"."contacts_allotment"
    ADD CONSTRAINT "allotment_pkey" PRIMARY KEY ("id");   

ALTER TABLE "public"."contacts_allotment"
  ADD CONSTRAINT "uq_contacts_allotment" UNIQUE ("contact_id", "date");

ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_pkey" PRIMARY KEY ("id");

-- ALTER TABLE ONLY "public"."notifications_user"
--     ADD CONSTRAINT "notifications_user_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."organisations"
    ADD CONSTRAINT "organisations_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."countries"
    ADD CONSTRAINT "countries_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."regions"
    ADD CONSTRAINT "regions_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."calendar"
    ADD CONSTRAINT "calendar_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."system_settings"
    ADD CONSTRAINT "system_settings_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."system_settings"
    ADD CONSTRAINT "system_settings_setting_pkey" UNIQUE ("setting_key");

ALTER TABLE ONLY "public"."entity_settings"
  ADD CONSTRAINT "entity_settings_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."entity_settings"
  ADD CONSTRAINT "uq_entity_setting" UNIQUE ("entity_id", "setting_key");

ALTER TABLE ONLY "public"."division_settings"
  ADD CONSTRAINT "division_settings_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."division_settings"
  ADD CONSTRAINT "uq_division_setting" UNIQUE ("division_id", "setting_key");

ALTER TABLE ONLY "public"."division_open"
  ADD CONSTRAINT "division_open_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."division_open"
  ADD CONSTRAINT "uq_division_open" UNIQUE ("division_id", "day_of_week");

ALTER TABLE ONLY "public"."division_closed"
  ADD CONSTRAINT "division_closed_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."division_closed"
  ADD CONSTRAINT "uq_division_closed" UNIQUE ("division_id", "date");

ALTER TABLE "public"."user_settings"
  ADD CONSTRAINT "uq_user_setting" UNIQUE ("user_id", "setting_key");

ALTER TABLE ONLY "public"."contacts_days"
  ADD CONSTRAINT "contacts_days_pkey" PRIMARY KEY ("id");

ALTER TABLE "public"."contacts_days"
  ADD CONSTRAINT "uq_contacts_days" UNIQUE ("contact_id", "day_of_week");

ALTER TABLE ONLY "public"."user_settings" 
  ADD CONSTRAINT "user_settings_pkey" PRIMARY KEY ("id");



-- ALTER TABLE "public"."contacts_days" ADD CONSTRAINT "availability_pkey" PRIMARY KEY ("id");
-- ALTER TABLE "public"."contacts_days" ADD CONSTRAINT "uq_contacts_days" UNIQUE ("contact_id", "day_of_week");
-- -- ALTER TABLE "public"."contacts_days" ADD CONSTRAINT "contacts_days_pkey" PRIMARY KEY ("contact_id", "day_of_week"); --@replace with ID column

--
--Tables with cascades (req. primary keys)
--

-- CREATE TABLE IF NOT EXISTS "public"."notifications_user" (
--     "id" "uuid" DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
--     "notification_id" "uuid" REFERENCES public.notifications(id) ON DELETE CASCADE,
--     "user_id" "uuid" REFERENCES public.user_profiles(user_id) ON DELETE CASCADE,
--     "is_read" boolean NOT NULL DEFAULT false,
--     "read_at" timestamptz NULL,
--     "created_at" timestamptz DEFAULT now() NOT NULL
-- );


--
-- Foreign keys
--

ALTER TABLE ONLY "public"."audit_logs"
    ADD CONSTRAINT "audit_logs_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."user_profiles"("user_id");

ALTER TABLE "public"."holding_user" 
    ADD CONSTRAINT "holding_user_email_unique" UNIQUE ("email");
    
ALTER TABLE "public"."holding_entity" 
    ADD CONSTRAINT "holding_entity_country_region_name" UNIQUE ("country_id", "region_id", "name");

ALTER TABLE ONLY "public"."user_settings"
    ADD CONSTRAINT "settings_user_fk" FOREIGN KEY ("user_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."contacts"
    ADD CONSTRAINT "contacts_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."contacts"
    ADD CONSTRAINT "contacts_user_id_fkey" FOREIGN KEY ("updated_by") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."entities"
    ADD CONSTRAINT "entities_entity_id_fkey" FOREIGN KEY ("country_id") REFERENCES "public"."countries"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."divisions"
    ADD CONSTRAINT "divisions_entity_id_fkey" FOREIGN KEY ("entity_id") REFERENCES "public"."entities"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."divisions"
    ADD CONSTRAINT "divisions_head_id_fkey" FOREIGN KEY ("head_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."divisions"
    ADD CONSTRAINT "divisions_manager_id_fkey" FOREIGN KEY ("manager_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."divisions"
    ADD CONSTRAINT "divisions_region_id_fkey" FOREIGN KEY ("region_id") REFERENCES "public"."regions"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."division_settings"
    ADD CONSTRAINT "settings_divisions_id_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."division_open"
    ADD CONSTRAINT "open_divisions_id_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."division_closed"
    ADD CONSTRAINT "closed_divisions_id_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."regions"
    ADD CONSTRAINT "regions_country_id_fkey" FOREIGN KEY ("country_id") REFERENCES "public"."countries"("id") ON DELETE SET NULL;

-- ALTER TABLE ONLY "public"."notifications"
--     ADD CONSTRAINT "notifications_user_fk" FOREIGN KEY ("user_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."organisations"
    ADD CONSTRAINT "organisations_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."calendar"
    ADD CONSTRAINT "calendar_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."calendar"
    ADD CONSTRAINT "calendar_beneficiary_id_fkey" FOREIGN KEY ("beneficiary_id") REFERENCES "public"."contacts"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."calendar"
    ADD CONSTRAINT "calendar_pic_id_fkey" FOREIGN KEY ("pic_id") REFERENCES "public"."contacts"("id") ON DELETE SET NULL;

ALTER TABLE "public"."notifications"
  ADD CONSTRAINT "notifications_calendar_fkey" FOREIGN KEY ("calendar_id") REFERENCES "public"."calendar"("id") ON DELETE SET NULL;

ALTER TABLE "public"."notifications"
  ADD CONSTRAINT "notifications_conctacts_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."notifications_user"
    ADD CONSTRAINT "notifications_user_notify_id_fkey" FOREIGN KEY ("notification_id") REFERENCES "public"."notifications"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."notifications_user"
    ADD CONSTRAINT "notifications_user_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_division_id_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_entity_id_fkey" FOREIGN KEY ("entity_id") REFERENCES "public"."entities"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_manager_id_fkey" FOREIGN KEY ("manager_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_region_id_fkey" FOREIGN KEY ("region_id") REFERENCES "public"."regions"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."user_profiles"
    ADD CONSTRAINT "user_profiles_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."contacts_allotment"
    ADD CONSTRAINT "allotment_contact_id_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."contacts_referrer"
    ADD CONSTRAINT "referrer_contact_id_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."contacts_referrer"
    ADD CONSTRAINT "referrer_division_id_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."contacts_referrer"
    ADD CONSTRAINT "referrer_user_id_fkey" FOREIGN KEY ("referrer_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."referrer_rating"
    ADD CONSTRAINT "referrer_rating_contact_id_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."referrer_rating"
    ADD CONSTRAINT "referrer_rating_rater_id_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."user_profiles"("user_id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."referrer_rating"
    ADD CONSTRAINT "referrer_rating_referrer_id_fkey" FOREIGN KEY ("referrer_id") REFERENCES "public"."user_profiles"("user_id") ON DELETE CASCADE;
-- ALTER TABLE "public"."contacts_days" 
--   ADD CONSTRAINT "availability_contact_id_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE CASCADE;

ALTER TABLE "public"."division_open" 
  ADD CONSTRAINT "division_open_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE CASCADE;

ALTER TABLE "public"."division_closed" 
  ADD CONSTRAINT "division_closed_fkey" FOREIGN KEY ("division_id") REFERENCES "public"."divisions"("id") ON DELETE CASCADE;

ALTER TABLE "public"."contacts_days"
  ADD CONSTRAINT "conctacts_days_fkey" FOREIGN KEY ("contact_id") REFERENCES "public"."contacts"("id") ON DELETE CASCADE;

--
--Indexes
--
--@
CREATE INDEX "idx_audit_logs_created_at_desc" ON "public"."audit_logs" ("created_at" DESC);

CREATE INDEX "idx_contacts_status" ON "public"."contacts"(status);

CREATE INDEX "idx_contacts_name_trgm" ON "public"."contacts" USING gin (name gin_trgm_ops);

CREATE INDEX "idx_contacts_phone" ON "public"."contacts" (phone);

CREATE INDEX "idx_contacts_postcode" ON "public"."contacts" (postcode);

CREATE INDEX "idx_contacts_name_btree" ON "public"."contacts" ("name");

CREATE INDEX "idx_contacts_region_id" ON "public"."contacts" ("region_id");

CREATE INDEX "idx_contacts_notes_contact_created_at_desc" ON "public"."contacts_notes" ("contact_id", "created_at" DESC)
  INCLUDE ("id", "note", "created_by", "updated_at", "updated_by");

CREATE INDEX "idx_contacts_notes_contact_id" ON "public"."contacts_notes" ("contact_id");

CREATE INDEX "idx_contacts_allotment_contact_date" ON "public"."contacts_allotment" ("contact_id", "date");

CREATE INDEX "idx_contacts_allotment_division_date" ON "public"."contacts_allotment" ("division_id", "date");

CREATE INDEX "idx_contacts_allotment_date_attended_serving_served_contact_id"
  ON "public"."contacts_allotment" ("date", "attended", "serving", "served", "contact_id");

CREATE INDEX "idx_contacts_allotment_division_date_type_attended"
  ON "public"."contacts_allotment" ("division_id", "date", "type", "attended");

CREATE INDEX "idx_contacts_allotment_contact_updated_at_desc"
  ON "public"."contacts_allotment" ("contact_id", "updated_at" DESC);

CREATE INDEX "idx_contacts_allotment_contact_attended_served_updated_at_desc"
  ON "public"."contacts_allotment" ("contact_id", "attended", "served", "updated_at" DESC);

CREATE INDEX "idx_allotment_contact_attended" ON "public"."contacts_allotment"("contact_id", "attended", "serving", "served", "updated_at")
  WHERE attended IS NOT NULL;

CREATE INDEX "idx_contacts_days_contact_id" ON "public"."contacts_days" ("contact_id");

CREATE INDEX "idx_contacts_referrer_contact_updated_at_desc" ON "public"."contacts_referrer" ("contact_id", "updated_at" DESC);

CREATE INDEX "idx_contacts_referrer_referrer_contact" ON "public"."contacts_referrer" ("referrer_id", "contact_id");

CREATE INDEX "idx_contacts_referrer_division_contact" ON "public"."contacts_referrer" ("division_id", "contact_id");

CREATE INDEX "idx_entities_name" ON "public"."entities" ("name");

CREATE INDEX "idx_divisions_entity_id" ON "public"."divisions" USING "btree" ("entity_id");

CREATE INDEX "idx_divisions_head_id" ON "public"."divisions" USING "btree" ("head_id");

CREATE INDEX "idx_user_profiles_full_name_gin" ON "public"."user_profiles" USING gin ("full_name" gin_trgm_ops);

CREATE INDEX "idx_user_profiles_email_gin" ON "public"."user_profiles" USING gin ("email" gin_trgm_ops);

CREATE INDEX "idx_user_profiles_division_id" ON "public"."user_profiles" USING "btree" ("division_id");

CREATE INDEX "idx_user_profiles_entity_id" ON "public"."user_profiles" USING "btree" ("entity_id");

CREATE INDEX "idx_user_profiles_manager_id" ON "public"."user_profiles" USING "btree" ("manager_id");

CREATE INDEX "idx_user_profiles_role" ON "public"."user_profiles" USING "btree" ("role");

-- CREATE INDEX "idx_user_profiles_user_id" ON "public"."user_profiles" USING "btree" ("user_id");

CREATE UNIQUE INDEX "one_head_per_entity" ON "public"."user_profiles" USING "btree" ("entity_id") WHERE (("role" = 'head'::"public"."role_enum") AND ("is_active" = true));

CREATE UNIQUE INDEX "one_manager_per_division" ON "public"."user_profiles" USING "btree" ("division_id") WHERE (("role" = 'manager'::"public"."role_enum") AND ("is_active" = true));

CREATE INDEX "idx_user_notifications_user_id" ON "public"."notifications_user" USING "btree" ("user_id");

CREATE INDEX "idx_user_notifications_notification_id" ON "public"."notifications_user" USING "btree" ("notification_id");

CREATE INDEX "calendar_created_at_idx" ON "public"."calendar" USING "btree" ("created_at");

CREATE INDEX "calendar_created_by_idx" ON "public"."calendar" USING "btree" ("created_by");

CREATE INDEX "calendar_beneficiary_id_idx" ON "public"."calendar" USING "btree" ("beneficiary_id");

CREATE INDEX "calendar_due_at_idx" ON "public"."calendar" USING "btree" ("due_at");

CREATE INDEX "calendar_pic_id_idx" ON "public"."calendar" USING "btree" ("pic_id");

CREATE INDEX "calendar_scheduled_at_idx" ON "public"."calendar" USING "btree" ("scheduled_at");

-- CREATE INDEX IF NOT EXISTS idx_contacts_days_contact_day
--   ON "public".contacts_days (contact_id, day_of_week);

CREATE OR REPLACE FUNCTION date_trunc_day(val timestamptz) --@functions in indexes need to be marked as immutable
RETURNS timestamptz
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
RETURN date_trunc('day', $1);

CREATE INDEX IF NOT EXISTS idx_division_open_division_day
  ON "public".division_open (division_id, day_of_week);

CREATE INDEX IF NOT EXISTS idx_division_closed_division_date_day 
  ON "public".division_closed (division_id, date_trunc_day(date::timestamptz));--@functions in indexes need to be marked as immutable

-- CREATE INDEX IF NOT EXISTS idx_contacts_allotment_contact_date_day
--   ON "public".contacts_allotment (contact_id, date_trunc_day(date::timestamptz));

CREATE INDEX IF NOT EXISTS idx_division_settings_division_key
  ON "public".division_settings (division_id, setting_key);
--
--Functions
--

-------------
-- Audit logs
CREATE OR REPLACE FUNCTION "public"."log_audit_event"("p_action" "text", "p_table_name" "text", "p_record_id" "uuid", "p_old_values" "jsonb" DEFAULT '{}'::"jsonb", "p_new_values" "jsonb" DEFAULT '{}'::"jsonb") RETURNS "uuid"
    LANGUAGE "plpgsql"
    SECURITY DEFINER
    SET "search_path" TO 'public', 'auth'
    AS $$
DECLARE
  v_id uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.audit_logs(id, user_id, action, table_name, record_id, old_values, new_values)
  VALUES (v_id, auth.uid(), p_action, p_table_name, p_record_id, COALESCE(p_old_values, '{}'::jsonb), COALESCE(p_new_values, '{}'::jsonb));
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_audit_logs(
    p_filters   jsonb,
    p_page      numeric DEFAULT 1,
    p_page_size numeric DEFAULT 5
) RETURNS TABLE (
    id                uuid,
    entity_id         uuid,
    user_id           uuid,
    action_type       text,
    table_name        text,
    record_id         uuid,
    old_values        jsonb,
    new_values        jsonb,
    metadata          jsonb,
    ip_address        text,
    user_agent        text,
    created_at        timestamptz,
    session_id        text,
    user_name         text,
    user_role         text,
    entity_name       text
)
LANGUAGE sql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
SELECT
    id, entity_id, user_id, action_type, table_name, record_id,
    old_values, new_values, metadata, ip_address, user_agent,
    created_at, session_id, user_name, user_role, entity_name
FROM public.v_audit_log_complete
WHERE
    /* action type filter */
    (p_filters ? 'actionType' IS FALSE OR action_type = p_filters->>'actionType')
    /* table name filter */
    AND (p_filters ? 'tableName' IS FALSE OR table_name = p_filters->>'tableName')
    /* user id filter */
    AND (p_filters ? 'userId' IS FALSE OR user_id::text = p_filters->>'userId')
    /* date range filter */
    AND (
        p_filters ? 'dateRange' IS FALSE
        OR (
            (p_filters->'dateRange' ? 'from' IS FALSE
             OR created_at >= ((p_filters->'dateRange'->>'from')::date)::timestamptz)
            AND (p_filters->'dateRange' ? 'to' IS FALSE
                 OR created_at < (((p_filters->'dateRange'->>'to')::date + INTERVAL '1 day')::timestamptz))
        )
    )
ORDER BY created_at DESC
LIMIT p_page_size
OFFSET ((p_page - 1) * p_page_size);
$$;


CREATE OR REPLACE FUNCTION "public"."admin_clear_audit_logs"(
    p_filters jsonb
)
RETURNS integer
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
DECLARE
    v_sql text := 'DELETE FROM public.audit_logs WHERE TRUE';
    v_cnt integer;
BEGIN
  IF p_filters ? 'actionType' THEN
    v_sql := v_sql || ' AND action = ' || quote_literal(p_filters->>'actionType');
  END IF;
  IF p_filters ? 'tableName' THEN
    v_sql := v_sql || ' AND table_name = ' || quote_literal(p_filters->>'tableName');
  END IF;
  IF p_filters ? 'userId' THEN
    v_sql := v_sql || ' AND user_id = ' || quote_literal(p_filters->>'userId');
  END IF;
  IF p_filters ? 'dateRange' THEN
    IF (p_filters->'dateRange') ? 'from' THEN
      v_sql := v_sql || ' AND created_at >= (' ||
        quote_literal(p_filters->'dateRange'->>'from') || '::date)::timestamptz';
    END IF;
    IF (p_filters->'dateRange') ? 'to' THEN
      v_sql := v_sql || ' AND created_at < (' ||
        quote_literal(p_filters->'dateRange'->>'to') || '::date + interval ''1 day'' )::timestamptz';
    END IF;
  END IF;
  EXECUTE v_sql;
  GET DIAGNOSTICS v_cnt = ROW_COUNT;
  RETURN v_cnt;
END;
$$;

--------------------------
-- Entity management
CREATE OR REPLACE FUNCTION "public"."admin_create_entity"("p_country_id" "uuid","p_name" "text", "p_code" "text" DEFAULT NULL::"text", p_referrer boolean DEFAULT NULL::boolean) RETURNS "uuid"
    LANGUAGE "plpgsql" SECURITY INVOKER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_is_admin boolean;
  v_uid uuid;
  --v_entity_id uuid;
  new_id uuid;
  new_row public.entities; --for audit log
BEGIN
  v_uid := auth.uid();
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;
  SELECT EXISTS (
    SELECT 1
    FROM public.user_profiles
    WHERE user_id = v_uid
      AND role = 'admin'
    LIMIT 1
  ) INTO v_is_admin;
  IF NOT v_is_admin THEN
    RAISE EXCEPTION 'Only admin can create entities';
  END IF;
  INSERT INTO public.entities (country_id, name, code, is_active, is_referrer, created_by)
  VALUES (p_country_id, p_name, p_code, true, p_referrer, v_uid)
    RETURNING * INTO new_row;
    new_id := new_row.id;
  --RETURNING id INTO v_entity_id;

  INSERT INTO public.entity_settings (
    entity_id,
    division_id,
    setting_key,
    setting_value
  )
  SELECT
    new_id,
    NULL,
    unnest(array['referrer_request', 'contact_notify', 'contact_approve', 'contact_ban'])::entity_setting_enum,
    unnest(array['manager', 'manager', 'manager', 'manager'])
  ON CONFLICT DO NOTHING;

  PERFORM log_audit_event('CREATE', 'entities', new_id, NULL, row_to_json(new_row)::jsonb);
  RETURN new_id;
  --RETURN v_entity_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_entities"()
RETURNS TABLE (
  id uuid,
  country_id uuid,
  country_name text,
  name text,
  code text,
  is_active boolean,
  is_referrer boolean,
  created_by uuid,
  created_at timestamp with time zone,
  updated_at timestamp with time zone
)
LANGUAGE sql
SET "search_path" TO 'public'
SECURITY DEFINER --@ needed for sign-up only. Debug
AS $$
  SELECT
    e.id, e.country_id, c.name as country_name, e.name, e.code, e.is_active, e.is_referrer, e.created_by, e.created_at, e.updated_at
  FROM entities e
  JOIN countries c ON c.id = e.country_id 
  ORDER BY name ASC;
$$;

--!Disallow entity type from being changed after created
CREATE OR REPLACE FUNCTION "public"."admin_update_entity"("p_entity_id" "uuid", "p_name" "text" DEFAULT NULL::"text", "p_code" "text" DEFAULT NULL::"text", "p_is_active" boolean DEFAULT NULL::boolean) RETURNS boolean
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_is_admin boolean;
  old_row jsonb; --for audit log
  new_row  public.entities; --for audit log
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;
  SELECT row_to_json(e)
  INTO old_row
  FROM public.entities e
  WHERE e.id = p_entity_id;
  SELECT EXISTS (
    SELECT 1
    FROM get_my_profile()
    WHERE role = 'admin'
    LIMIT 1
  ) INTO v_is_admin;
  IF NOT v_is_admin THEN
    RAISE EXCEPTION 'Only admin can update entities';
  END IF;
  UPDATE public.entities
  SET
    name = COALESCE(p_name, name),
    code = COALESCE(p_code, code),
    is_active = COALESCE(p_is_active, is_active),
    updated_at = now()
  WHERE id = p_entity_id
  RETURNING * INTO new_row;
  PERFORM log_audit_event('UPDATE', 'entities', p_entity_id, old_row, row_to_json(new_row)::jsonb);
  RETURN FOUND;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."admin_delete_entity"("p_entity_id" "uuid") RETURNS boolean
    LANGUAGE "plpgsql" SECURITY INVOKER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_is_admin boolean;
  v_uid uuid;
  old_row jsonb; --for audit_log
BEGIN
  v_uid := auth.uid();
  
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;
  
  SELECT EXISTS (
    SELECT 1 
    FROM public.user_profiles 
    WHERE user_id = v_uid 
      AND role = 'admin'
    LIMIT 1
  ) INTO v_is_admin;
  
  IF NOT v_is_admin THEN
    RAISE EXCEPTION 'Only admin can delete entities';
  END IF;

  SELECT row_to_json(e)::jsonb
  INTO old_row
  FROM public.entities e
  WHERE e.id = p_entity_id;

  DELETE FROM public.entities
  WHERE id = p_entity_id;
  PERFORM log_audit_event('DELETE', 'entities', p_entity_id, old_row, NULL);
  
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."update_entity_head"()
RETURNS trigger
LANGUAGE "plpgsql"
SECURITY DEFINER
SET "search_path" TO 'public', 'auth'
AS $$
DECLARE
  v_has_other_head boolean;
BEGIN
  IF NEW."role" = 'head' AND (OLD IS NULL OR OLD."role" <> 'head') THEN
    SELECT EXISTS (
      SELECT 1
      FROM "public"."user_profiles"
      WHERE "role" = 'head'
        AND "entity_id" = NEW."entity_id"
        AND "user_id" <> NEW."user_id"
      LIMIT 1
    ) INTO v_has_other_head;
    IF NOT v_has_other_head THEN
      UPDATE "public"."entities"
        SET "head_id" = NEW."user_id"
      WHERE "id" = NEW."entity_id";
    END IF;
  END IF;
  IF OLD IS NOT NULL AND OLD."role" = 'head' AND NEW."role" <> 'head' THEN
    IF EXISTS (
      SELECT 1
      FROM "public"."entities"
      WHERE "id" = NEW."entity_id"
        AND "head_id" = NEW."user_id"
    ) THEN
      UPDATE "public"."entities"
        SET "head_id" = NULL
      WHERE "id" = NEW."entity_id";
    END IF;
  END IF;
  RETURN NEW;
END;
$$;




-- Settings - system, entity & division
CREATE OR REPLACE FUNCTION "public"."get_system_settings"() RETURNS TABLE(
id uuid,
setting_key text,
setting_value text,
updated_by uuid,
updated_at timestamp with time zone
)
LANGUAGE "sql" STABLE SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
  SELECT id, setting_key, setting_value, updated_by, updated_at 
  FROM public.system_settings 
  ORDER BY setting_key ASC
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_system_setting"(
    p_setting_key text,
    p_setting_value text
) RETURNS void 
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
    INSERT INTO system_settings (setting_key, setting_value)
    VALUES (p_setting_key, p_setting_value)
    ON CONFLICT (setting_key) DO UPDATE
    SET setting_value = EXCLUDED.setting_value;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_entity_settings"("p_entity_id" "uuid") RETURNS TABLE(
id uuid,
entity_id uuid,
division_id text,
setting_key text,
setting_value text,
updated_at timestamp with time zone
)
LANGUAGE "sql" STABLE SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
  SELECT id, entity_id, division_id, setting_key::text, setting_value, updated_at 
  FROM public.entity_settings 
  WHERE entity_id = p_entity_id
  AND setting_key IN ('referrer_request', 'contact_notify', 'contact_approve', 'contact_ban')
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_entity_setting"(
    p_entity_id uuid,
    p_setting_key text,
    p_setting_value text
) RETURNS void 
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update settings';
    END IF;
    INSERT INTO entity_settings (entity_id, setting_key, setting_value)
    VALUES (p_entity_id, p_setting_key::entity_setting_enum, p_setting_value)
    ON CONFLICT (entity_id, setting_key) DO UPDATE
    SET setting_value = EXCLUDED.setting_value;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_division_settings"("p_division_id" "uuid") RETURNS TABLE(
id uuid,
division_id text,
setting_key text,
setting_value text,
updated_at timestamp with time zone
)
LANGUAGE "sql" STABLE SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
  SELECT id, division_id, setting_key::text, setting_value, updated_at 
  FROM public.division_settings 
  WHERE division_id = p_division_id
  AND setting_key IN ('fee', 'allotment_weeks', 'exclusion_weeks', 'frequency')
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_division_setting"(
    p_division_id uuid,
    p_setting_key text,
    p_setting_value text
) RETURNS void 
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update settings';
    END IF;
    INSERT INTO division_settings (division_id, setting_key, setting_value)
    VALUES (p_division_id, p_setting_key::division_setting_enum, p_setting_value)
    ON CONFLICT (division_id, setting_key) DO UPDATE
    SET setting_value = EXCLUDED.setting_value;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_user_settings"(
  "p_user_id" "uuid"
  ) RETURNS TABLE(
  id uuid,
  user_id uuid,
  setting_key text, 
  setting_value text,
  updated_at timestamp with time zone
)
LANGUAGE "sql" STABLE SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
  SELECT id, user_id, setting_key::text, setting_value, updated_at 
  FROM public.user_settings
  WHERE user_id = p_user_id
  AND setting_key IN ('dark_mode', 'notification_email', 'notification_tasks', 'notification_calendar', 'two_FA')
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_user_setting"(
    p_user_id uuid,
    p_setting_key text,
    p_setting_value text
) RETURNS void 
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update settings';
    END IF;
    INSERT INTO user_settings (user_id, setting_key, setting_value)
    VALUES (p_user_id, p_setting_key::user_setting_enum, p_setting_value)
    ON CONFLICT (user_id, setting_key) DO UPDATE
    SET setting_value = EXCLUDED.setting_value;
END;
$$;

-- Admin helpers
-- Prevent infinite recurrsion for admin CRUD on users. For use within the DB
CREATE OR REPLACE FUNCTION "public"."get_my_profile"() RETURNS TABLE("role" "text", "entity_id" "uuid", "division_id" "uuid", "is_active" boolean)
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public', 'auth'
    AS $$
  SELECT role, entity_id, division_id, is_active
  FROM public.user_profiles 
  WHERE user_id = auth.uid()
$$;

-- RPC in useAdminUsers hook
CREATE OR REPLACE FUNCTION "public"."get_users_with_profiles"("p_query" "text" DEFAULT NULL::"text", "p_role" "text" DEFAULT NULL::"text") 
RETURNS TABLE(
  "id" "uuid", 
  "email" "text", 
  "full_name" "text", 
  "role" "text", 
  "is_active" boolean,
  "entity_id" "uuid", 
  "division_id" "uuid", 
  "manager_id" "uuid",
  "region_id" "uuid" --, 
  --"status" "text"
  )
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public', 'auth'
    AS $$
  SELECT 
    up.user_id AS id,
    au.email,
    up.full_name,
    up.role::text AS role,
    up.is_active,
    up.entity_id,
    up.division_id,
    up.manager_id,
    up.region_id --,
    --CASE WHEN up.is_active THEN 'active' ELSE 'inactive' END AS status
  FROM public.user_profiles up
  LEFT JOIN auth.users au ON au.id = up.user_id
  WHERE (p_query IS NULL OR up.full_name ILIKE '%' || p_query || '%' OR au.email ILIKE '%' || p_query || '%')
    AND (p_role IS NULL OR up.role::text = p_role)
  ORDER BY up.full_name;
$$;

CREATE OR REPLACE FUNCTION "public"."get_user_profile_info"("p_user_id" "uuid") 
RETURNS TABLE(
  id uuid,
  role text, 
  entity_id uuid, 
  region_id uuid, 
  division_id uuid,
  full_name text,
  is_active boolean)
LANGUAGE "plpgsql"
SET "search_path" TO 'public'
SECURITY DEFINER
AS $$
BEGIN --@@@ add role level checks - allow all users with a role and that are currently active
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can perform this action';
  END IF;
  RETURN QUERY
  SELECT up.id, up.role::text, up.entity_id, up.region_id, up.division_id, up.full_name, up.is_active
  FROM public.user_profiles up
  WHERE up.user_id = p_user_id
  LIMIT 1; 
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_manager_by_division"("p_division_id" "uuid")
RETURNS uuid
LANGUAGE sql STABLE 
SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
  SELECT up.user_id
  FROM public.user_profiles up
  WHERE up.division_id = p_division_id
    AND up.role = 'manager'
    AND up.is_active = true
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION "public"."preserve_non_admin_fields"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'public', 'auth', 'pg_catalog'
    AS $$
DECLARE
v_role text;
v_entity uuid;
v_division uuid;
BEGIN
    SELECT role::text, entity_id, division_id INTO v_role, v_entity, v_division
    FROM "public"."get_my_profile"();
  IF TG_OP = 'UPDATE' AND auth.uid() IS NOT NULL THEN
    IF v_role = 'admin' THEN
      RETURN NEW;
    ELSIF v_role IN ('head', 'manager') THEN
      NEW.entity_id := OLD.entity_id;
    ELSIF v_role = 'branch_manager' THEN
      NEW.entity_id := OLD.entity_id;
      NEW.division_id := OLD.division_id;
      NEW.manager_id := OLD.manager_id;
    ELSE
      NEW.role        := OLD.role;
      NEW.entity_id   := OLD.entity_id;
      NEW.division_id := OLD.division_id;
      NEW.manager_id  := OLD.manager_id;
      NEW.is_active   := OLD.is_active;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- User & entity holding and approval
CREATE OR REPLACE FUNCTION "public"."validate_and_insert_holding"(
    p_email text,
    p_full_name text,
    p_phone text,
    p_country_id uuid,
    p_region_id uuid,
    p_entity_id uuid,
    p_entity_name text,
    p_is_referrer boolean,
    p_is_head boolean
) RETURNS TABLE(holding_user_id uuid, holding_entity_id uuid)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_user_id uuid;
    v_entity_id uuid;
    v_role public.role_enum;
BEGIN
    IF EXISTS (SELECT 1 FROM public.user_profiles WHERE email = p_email) THEN
        RAISE EXCEPTION 'Email % is already registered.', p_email;
    END IF;

    IF EXISTS (SELECT 1 FROM public.holding_user WHERE email = p_email) THEN
        RAISE EXCEPTION 'An application using the email address % has already been received.', p_email;
    END IF;

    v_role := CASE WHEN p_is_head THEN 'head'::public.role_enum --END,
              WHEN p_is_referrer AND NOT p_is_head THEN 'referrer'::public.role_enum
              ELSE 'pending'::public.role_enum END;

    IF p_is_head THEN
        IF EXISTS (SELECT 1 FROM public.holding_entity WHERE country_id = p_country_id AND region_id = p_region_id AND name = p_entity_name) THEN
            RAISE EXCEPTION 'Entity name % already exists in region %.', p_entity_name, p_region_id;
        END IF;
    END IF;

    v_entity_id = CASE WHEN p_is_head THEN gen_random_uuid() ELSE p_entity_id END;

    INSERT INTO public.holding_user (
        user_id, full_name, email, phone, role, country_id, region_id, entity_id, created_at, updated_at
    ) VALUES (
        gen_random_uuid(), p_full_name, p_email, p_phone, v_role, p_country_id, p_region_id, v_entity_id,
        now(), now()
    ) RETURNING user_id INTO v_user_id;

    IF p_is_head THEN
        INSERT INTO public.holding_entity (
            id, country_id, region_id, name, is_referrer, head_id, created_at, updated_at
        ) VALUES (
            v_entity_id, p_country_id, p_region_id, p_entity_name, p_is_referrer, v_user_id, now(), now()
        ) RETURNING id INTO v_entity_id;
    END IF;

    RETURN QUERY SELECT v_user_id, v_entity_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."approve_new_user"(
    p_holding_user_id uuid,
    p_auth_id uuid,
    p_full_name text DEFAULT NULL
) RETURNS TABLE(success boolean, entity_id uuid, error_msg text)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_user public.holding_user;
    v_role public.role_enum;
    v_entity_id uuid;
    v_head_entity_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can perform this action';
    END IF;
    SELECT pr.role::public.role_enum, pr.entity_id INTO v_role, v_entity_id
      FROM "public"."get_my_profile"() pr;
    IF v_role NOT IN ('head', 'manager') THEN
      RAISE EXCEPTION 'Only admin or head users can perform this action';
    END IF; 

    SELECT * INTO v_user FROM public.holding_user hu WHERE hu.user_id = p_holding_user_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'User application not found';
    END IF;

    v_role := v_user.role::public.role_enum;

    IF v_role::text = 'head' THEN
      SELECT public.approve_entity(p_holding_user_id) INTO v_head_entity_id;
    END IF;

    v_entity_id := CASE WHEN v_role::text = 'head' THEN 
      v_head_entity_id
      ELSE v_user.entity_id END;

    INSERT INTO public.user_profiles (user_id, full_name, email, phone, role, entity_id, is_active)
    VALUES (p_auth_id, COALESCE(p_full_name, v_user.full_name), v_user.email, v_user.phone, v_role, v_entity_id, true)
    ON CONFLICT (user_id) DO NOTHING;

    INSERT INTO public.user_settings (user_id, setting_key, setting_value)
    SELECT p_auth_id, unnest(array['dark_mode','notification_email','notification_tasks','notification_calendar','two_FA'])::user_setting_enum,
           unnest(array['false','false','true','true','false'])
    ON CONFLICT (user_id, setting_key) DO NOTHING;

    IF FOUND THEN
      PERFORM public.delete_holding(p_holding_user_id);
    END IF;

    RETURN QUERY SELECT true, COALESCE(v_entity_id, NULL::uuid), NULL::text;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."approve_entity"(p_head_id uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
    v_holding_entity public.holding_entity;
    v_new_entity_id uuid;
BEGIN
    SELECT * INTO v_holding_entity FROM public.holding_entity WHERE head_id = p_head_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Holding entity not found for this user application';
    END IF;

    INSERT INTO public.entities (country_id, name, code, is_active, is_referrer, head_id, created_by)
    VALUES (v_holding_entity.country_id, v_holding_entity.name, v_holding_entity.code, true, v_holding_entity.is_referrer, NULL, p_head_id)
    RETURNING id INTO v_new_entity_id;

    INSERT INTO public.entity_settings (entity_id, division_id, setting_key, setting_value)
    SELECT v_new_entity_id, NULL,
           unnest(array['referrer_request','contact_notify','contact_approve','contact_ban'])::entity_setting_enum,
           unnest(array['manager','manager','manager','manager'])
    ON CONFLICT DO NOTHING;

    DELETE FROM public.holding_entity WHERE head_id = p_head_id;
    RETURN v_new_entity_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."get_holding_users"() RETURNS TABLE(
    id uuid, full_name text, email text, phone text, role text, country_id uuid, region_id uuid, entity_id uuid, 
    created_at timestamptz, updated_at timestamptz
) LANGUAGE sql SECURITY INVOKER SET search_path TO 'public' AS $$
    SELECT user_id, full_name, email, phone, role::text, country_id, region_id, entity_id, created_at, updated_at
    FROM holding_user ORDER BY created_at DESC;
$$;

CREATE OR REPLACE FUNCTION "public"."get_holding_entities"() RETURNS TABLE(
    id uuid, country_id uuid, country_name text, region_id uuid, region_name text, name text, code text, head_id uuid, is_referrer boolean, created_at timestamptz
) LANGUAGE sql SECURITY INVOKER SET search_path TO 'public' AS $$
    SELECT he.id, he.country_id, c.name AS country_name, he.region_id, r.name AS region_name, he.name, he.code, he.head_id, he.is_referrer, he.created_at
    FROM holding_entity he 
    LEFT JOIN public.countries c ON c.id = he.country_id
    LEFT JOIN public.regions r ON r.id = he.region_id
    ORDER BY created_at DESC;
$$;

CREATE OR REPLACE FUNCTION "public"."get_holding_combined"(p_id uuid DEFAULT NULL)
RETURNS TABLE(
    id uuid, 
    full_name text, 
    email text, 
    phone text,
    role text, 
    country_id uuid, 
    region_id uuid, 
    entity_id uuid,
    created_at timestamptz, 
    entity_name text, 
    entity_code text, 
    entity_is_referrer boolean
)
LANGUAGE sql SECURITY DEFINER
SET search_path TO 'public'
AS $$
    SELECT
        hu.user_id, hu.full_name, hu.email, hu.phone, hu.role::text, hu.country_id, hu.region_id, hu.entity_id, hu.created_at, he.name, he.code, he.is_referrer
    FROM holding_user hu
    LEFT JOIN holding_entity he ON he.head_id = hu.user_id
    WHERE p_id IS NULL OR hu.id = p_id
    ORDER BY hu.created_at DESC;
$$;

CREATE OR REPLACE FUNCTION public.delete_holding(p_user_id uuid)
RETURNS boolean
LANGUAGE plpgsql SECURITY INVOKER
SET search_path TO 'public'
AS $$
BEGIN
    DELETE FROM public.holding_entity WHERE head_id = p_user_id;
    DELETE FROM public.holding_user WHERE user_id = p_user_id;
    RETURN FOUND;
END;
$$;

-- User management
CREATE OR REPLACE FUNCTION "public"."validate_user_profile_assignment"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO 'public'
    AS $$
BEGIN
  -- Admin should have no entity/team
  IF NEW.role = 'admin' AND (NEW.entity_id IS NOT NULL OR NEW.division_id IS NOT NULL) THEN
    RAISE WARNING 'Admin role should not have entity_id or team (division_id) assigned. Auto-clearing.';
    NEW.entity_id := NULL;
    NEW.division_id := NULL;
    NEW.manager_id := NULL;
  END IF;
  -- Head should have entity but ideally no division_id (assigned via divisions.head_id)
  IF NEW.role = 'head' AND NEW.entity_id IS NULL THEN
    RAISE EXCEPTION 'Head role must have entity_id assigned';
  END IF;
  -- Manager should have entity and team
  IF NEW.role = 'manager' THEN
    IF NEW.entity_id IS NULL THEN
      RAISE EXCEPTION 'Manager role must have entity_id assigned';
    END IF;
    IF NEW.division_id IS NULL THEN
      RAISE EXCEPTION 'Manager role must have team (division_id) assigned';
    END IF;
  END IF;
  -- Associates/Branch Manager should have entity, team, and manager
  IF NEW.role IN ('associate', 'branch_manager') THEN
    IF NEW.entity_id IS NULL THEN
      RAISE EXCEPTION 'Associate role must have entity_id assigned';
    END IF;
    IF NEW.division_id IS NULL THEN
      RAISE EXCEPTION 'Associate role must have team (division_id) assigned';
    END IF;
    IF NEW.manager_id IS NULL THEN
      RAISE WARNING 'Associate role should have manager_id assigned';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."admin_update_user_profile"(
  "p_profile_id" "uuid", 
  "p_role" "public"."role_enum" DEFAULT NULL,
  "p_is_active" boolean DEFAULT true,
  "p_entity_id" "uuid" DEFAULT NULL, 
  "p_division_id" "uuid" DEFAULT NULL, 
  "p_manager_id" "uuid" DEFAULT NULL, 
  "p_region_id" "uuid" DEFAULT NULL
  ) 
  RETURNS boolean
    LANGUAGE "plpgsql" SECURITY INVOKER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_is_allowed boolean;
  v_uid uuid;
  v_target_profile_id uuid;
  old_row jsonb; --for audit log
  new_row  public.user_profiles; --for audit log
BEGIN
  v_uid := auth.uid();
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;
  SELECT row_to_json(up)
  INTO old_row
  FROM public.user_profiles up
  WHERE up.user_id = p_profile_id;
  SELECT EXISTS (
    SELECT 1
    FROM public.user_profiles
    WHERE user_id = v_uid
      AND role::text IN ('admin', 'head', 'manager', 'branch_manager')
    LIMIT 1
  ) INTO v_is_allowed;
  IF NOT v_is_allowed THEN
    RAISE EXCEPTION 'You do not have premission to update these user details';
  END IF;
  SELECT id
  INTO v_target_profile_id
  FROM public.user_profiles
  WHERE id = p_profile_id
     OR user_id = p_profile_id
  LIMIT 1;
  IF v_target_profile_id IS NULL THEN
    RAISE NOTICE 'Profile not found for identifier %', p_profile_id;
    RETURN FALSE;
  END IF;
  UPDATE public.user_profiles
  SET
    role = COALESCE(p_role, role),
    is_active = COALESCE(p_is_active, is_active),
    entity_id = p_entity_id,
    division_id = p_division_id,
    manager_id = COALESCE(p_manager_id, manager_id),
    region_id = p_region_id,
    updated_at = now()
  WHERE id = v_target_profile_id
  RETURNING * INTO new_row;
  PERFORM log_audit_event('UPDATE', 'user_profiles', p_profile_id, old_row, row_to_json(new_row)::jsonb);
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."admin_delete_user"("p_id" "uuid") RETURNS "jsonb"
    LANGUAGE "plpgsql" SECURITY INVOKER
    SET "search_path" TO 'public'
    AS $$
DECLARE
  v_user_id uuid := p_id;
  v_profile_id uuid;
  v_role text;
  old_row jsonb; --for audit_log
BEGIN
  SELECT up.role INTO v_role
  FROM get_user_profile_info(auth.uid()) up;
  IF v_role != 'admin' THEN
    RAISE EXCEPTION 'Only admins can delete users';
  END IF;
  IF v_user_id = auth.uid() THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'Cannot delete your own account'
    );
  END IF;
  SELECT row_to_json(up2)::jsonb
  INTO old_row
  FROM get_user_profile_info(p_id) up2;
  SELECT up3.id INTO v_profile_id
  FROM get_user_profile_info(p_id) up3;
  DELETE FROM user_profiles
  WHERE id = v_profile_id;
  PERFORM log_audit_event('DELETE', 'user_profiles', p_id, old_row, NULL);
  RETURN jsonb_build_object(
    'success', true,
    'message', 'User profile deleted successfully. Auth user still exists in auth.users'
  );
EXCEPTION
  WHEN OTHERS THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', SQLERRM
    );
END;
$$;

-- User profile access for user RPCs
CREATE OR REPLACE FUNCTION "public"."user_get_profile"()
RETURNS TABLE(
  id uuid,
  user_id uuid,
  full_name text,
  email text,
  phone text,
  role text,
  entity_id uuid,
  entity text,
  division_id uuid,
  division text,
  region_id uuid,
  region text,
  manager_id uuid,
  is_active BOOLEAN,
  created_at timestamp with time zone,
  updated_at timestamp with time zone   
)
LANGUAGE sql STABLE
SET "search_path" TO 'public'
SECURITY INVOKER
AS $$
  SELECT
    up.id,
    up.user_id,
    up.full_name,
    up.email,
    up.phone,
    up.role::text AS role,
    up.entity_id,
    e.name      AS entity,
    up.division_id,
    d.name      AS division,
    up.region_id,
    r.name      AS region,
    up.manager_id,
    up.is_active,
    up.created_at,
    up.updated_at       
  FROM public.user_profiles up
  LEFT JOIN public.entities e   ON e.id = up.entity_id
  LEFT JOIN public.divisions d   ON d.id = up.division_id
  LEFT JOIN public.regions r ON r.id = up.region_id
  WHERE up.user_id = auth.uid()
  LIMIT 1;                   
$$;

CREATE OR REPLACE FUNCTION "public"."user_update_profile"(
  p_user_id uuid, 
  p_full_name text, 
  p_phone text
  )
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update a user profile';
    END IF;
  UPDATE public.user_profiles
  SET full_name = coalesce(p_full_name, full_name),
      phone = coalesce(p_phone, phone),
      updated_at = now()
  WHERE user_id = p_user_id;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."update_user_password"(p_old_password varchar, p_new_password varchar) --source: https://github.com/supabase/cli/issues/568
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET "search_path" TO 'public', 'auth', 'extensions'
AS $$
DECLARE
_uid uuid; 
user_id uuid; 
BEGIN
  IF (p_new_password = '') IS NOT FALSE THEN
    RAISE EXCEPTION 'new password is empty';
  ELSIF char_length(p_new_password) < 6 THEN
    RAISE EXCEPTION 'Your password must be at least 6 characters in length';
  END IF;
  user_id := auth.uid();
  SELECT id INTO _uid
  FROM auth.users
  WHERE id = user_id
  AND encrypted_password = crypt(p_old_password::text, auth.users.encrypted_password);
  IF NOT FOUND THEN
    RAISE EXCEPTION 'incorrect password';
  END IF;

  UPDATE auth.users SET 
  encrypted_password =
  crypt(p_new_password, gen_salt('bf'))
  WHERE id = user_id;
  RETURN FOUND;
END;
$$;

-- Country management
CREATE OR REPLACE FUNCTION public."get_countries"()
RETURNS TABLE (
  id uuid,
  name text,
  code text,
  currency_symbol text,
  is_active boolean,
  created_at timestamptz
)
LANGUAGE sql
SET "search_path" TO 'public'
SECURITY DEFINER --@ needed for sign-up and others. Debug
AS $$
  SELECT
    id, name, code, currency_symbol, is_active, created_at
  FROM countries
  -- WHERE is_active = true
  ORDER BY name ASC;
$$;

CREATE OR REPLACE FUNCTION public."create_country"(
    p_name text,
    p_code text,
    p_currency text
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
    new_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can add countries';
    END IF;
    INSERT INTO public.countries (name, code, currency_symbol, is_active)
    VALUES (p_name, p_code, p_currency, true)
    RETURNING id INTO new_id;
    RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION public."update_country"(
  p_id uuid,
  p_name text,
  p_code text,
  p_currency text,
  p_is_active boolean
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update countries';
    END IF;
  UPDATE public.countries
  SET    name = COALESCE(p_name, name),
         code = COALESCE(p_code, code),
         currency_symbol = COALESCE(p_currency, currency_symbol),
         is_active = COALESCE(p_is_active, is_active)
  WHERE  id = p_id;
  RETURN FOUND;
END;
$$;


-- Region management
CREATE OR REPLACE FUNCTION "public"."get_regions"()
RETURNS TABLE (
  id uuid,
  country_id uuid,
  country_name text, 
  name text,
  code text,
  is_active boolean,
  created_at timestamptz
)
LANGUAGE sql
SET "search_path" TO 'public'
SECURITY DEFINER --@ needed for sign-up and others. Debug
AS $$
  SELECT
    r.id, r.country_id, c.name as country_name, r.name, r.code, r.is_active, r.created_at
  FROM regions r
  JOIN countries c ON c.id = r.country_id
  -- WHERE is_active = true
  ORDER BY r.name ASC;
$$;

CREATE OR REPLACE FUNCTION public."create_region"(
    p_name text,
    p_code text,
    p_country_id uuid
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
    new_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can add regions';
    END IF;
    INSERT INTO public.regions (country_id, name, code, is_active)
    VALUES (p_country_id, p_name, p_code, true)
    RETURNING id INTO new_id;
    RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION public."update_region"(
  p_id uuid,
  p_country_id uuid,
  p_name text,
  p_code text,
  p_is_active boolean
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update regions';
    END IF;
  UPDATE public.regions
  SET   country_id = COALESCE(p_country_id, country_id), 
        name = COALESCE(p_name, name),
        code = COALESCE(p_code, code),
        is_active = COALESCE(p_is_active, is_active)
  WHERE id = p_id;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public."delete_region"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can delete regions';
    END IF;
  DELETE FROM public.regions
  WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have the required privilages to complete this action';
  END IF;
  RETURN FOUND;
END;
$$;


-- Contact management
CREATE OR REPLACE FUNCTION "public"."create_contact"(
  p_name        text DEFAULT '',
  p_email       text DEFAULT '',
  p_gender public.gender_enum DEFAULT NULL,
  p_age_bracket public.age_enum DEFAULT NULL,
  p_phone       text DEFAULT '',
  p_address     text DEFAULT '',
  p_postcode    text DEFAULT '',
  p_region_id   uuid DEFAULT NULL,
  p_adults      numeric DEFAULT 1,
  p_children_gt16 numeric DEFAULT 0,
  p_children_lt16 numeric DEFAULT 0,
  p_notes       text DEFAULT '',
  p_sensitive   boolean DEFAULT false,
  p_pinned      boolean DEFAULT false,
  p_status      "public"."beneficiary_enum" DEFAULT 'inactive',
  p_delayed_days numeric DEFAULT 7,
  p_duration_request integer DEFAULT NULL,
  p_user_id     uuid DEFAULT NULL,
  p_owner_id    uuid DEFAULT NULL,
  p_days        integer[] DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
  v_caller_role text;
  v_caller_entity_id uuid;
  v_owner_entity_id uuid;
  v_contact_id uuid;
  v_division_id uuid;
  v_open_days_count integer;
  new_row public.contacts;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can add beneficiaries';
  END IF;

  SELECT role::text, entity_id
    INTO v_caller_role, v_caller_entity_id
    FROM get_user_profile_info(auth.uid());

  IF v_caller_role IN ('admin', 'head', 'manager', 'branch_manager') THEN
    NULL;
  ELSIF v_caller_role IN ('referrer', 'specialist', 'associate') THEN
    IF p_status::text = 'active' THEN
      RAISE EXCEPTION 'You can only add as an inactive or pending beneficiary';
    END IF;
  END IF;

  v_contact_id := gen_random_uuid();
  IF p_status::text != 'active' THEN
    INSERT INTO "public"."contacts"
      (id, name, email, gender, age_bracket, phone, street_address, postcode, region_id, adults_count, children_gt16, children_lt16, notes, status, delayed_days, duration_request, updated_by, owner_id, created_by)
    VALUES
      (v_contact_id, p_name, p_email, p_gender, p_age_bracket, p_phone, p_address, p_postcode, p_region_id, p_adults, p_children_gt16, p_children_lt16, p_notes, p_status, p_delayed_days, p_duration_request, p_user_id, p_owner_id, p_user_id);

    IF p_days IS NOT NULL AND array_length(p_days, 1) > 0 THEN
      INSERT INTO public.contacts_days (contact_id, day_of_week, is_available)
        SELECT v_contact_id, day_of_week, true FROM unnest(p_days) AS t(day_of_week);
    END IF;
  END IF;

  IF p_status::text = 'active' THEN
    SELECT entity_id, division_id
      INTO v_owner_entity_id, v_division_id
      FROM get_user_profile_info(p_owner_id);

    IF v_owner_entity_id IS DISTINCT FROM v_caller_entity_id THEN
      RAISE EXCEPTION 'You can only assign beneficiaries to branches linked to your organisation';
    END IF;
    SELECT COUNT(*) INTO v_open_days_count FROM public.division_open WHERE division_id = v_division_id AND is_open = true;
    IF v_open_days_count = 0 THEN
        RAISE EXCEPTION 'Branch is not currently active';
    END IF;
    INSERT INTO "public"."contacts"
      (id, name, email, phone, street_address, postcode, region_id, adults_count, children_gt16, children_lt16, notes, status, delayed_days, updated_by, owner_id, created_by)
    VALUES
      (v_contact_id, p_name, p_email, p_phone, p_address, p_postcode, p_region_id, p_adults, p_children_gt16, p_children_lt16, p_notes, 'inactive', p_delayed_days, p_user_id, p_owner_id, p_user_id);
    IF p_days IS NOT NULL AND array_length(p_days, 1) > 0 THEN
      INSERT INTO public.contacts_days (contact_id, day_of_week, is_available)
        SELECT v_contact_id, day_of_week, true FROM unnest(p_days) AS t(day_of_week);
    END IF;
    UPDATE "public"."contacts"
      SET status = p_status, updated_at = now()
      WHERE id = v_contact_id;
  END IF;

  PERFORM handle_contact_note(v_contact_id, p_notes, p_sensitive, p_pinned, p_user_id, p_user_id);

  SELECT * INTO new_row FROM "public"."contacts" WHERE id = v_contact_id;
  PERFORM log_audit_event('CREATE', 'contacts', v_contact_id, NULL, row_to_json(new_row)::jsonb);
  RETURN v_contact_id;
END;
$$;



CREATE OR REPLACE FUNCTION "public"."get_contacts"(p_order_desc boolean DEFAULT false)
RETURNS TABLE (
  id uuid,
  name text,
  email text,
  gender public.gender_enum,
  age_bracket public.age_enum,
  phone text,
  street_address text,
  postcode text,
  region_id uuid,
  adults numeric,
  children_gt16 numeric,
  children_lt16 numeric,
  infant boolean,
  allergies boolean,
  vegetarian boolean,
  hallal boolean,
  status text,
  delayed_days numeric,
  duration_request integer,
  user_id uuid,
  owner_id uuid,
  notes text,
  created_at timestamp with time zone,
  referrer_code text,
  attended_at text
)
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can view beneficiaries';
  END IF;
  RETURN QUERY 
  SELECT
    c.id, c.name, c.email, c.gender, c.age_bracket, c.phone, c.street_address, c.postcode, c.region_id, 
    c.adults_count AS adults, c.children_gt16, c.children_lt16, c.infant, 
    c.allergies, c.vegetarian, c.hallal, 
    c.status::text, c.delayed_days, c.duration_request, c.updated_by AS user_id, c.owner_id, c.notes, c.created_at,
    (SELECT e.code
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
     JOIN public.entities e ON e.id = up.entity_id
     WHERE cr.contact_id = c.id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_code,
    (SELECT ca.date::text
    FROM public.contacts_allotment ca
    WHERE
      ca.contact_id = c.id         
      AND ca.attended = TRUE          
      AND ca.serving  = FALSE         
      AND ca.served   = FALSE          
      AND ca.updated_at IS NOT NULL
      ORDER BY ca.updated_at DESC
      limit 1) AS attended_at
  FROM public.contacts c
  ORDER BY
    CASE WHEN p_order_desc THEN c.name END DESC,
    CASE WHEN NOT p_order_desc THEN c.name END ASC,

    /* email – same logic for the second column */
    CASE WHEN p_order_desc THEN c.email END DESC,
    CASE WHEN NOT p_order_desc THEN c.email END ASC
  OFFSET 0
  LIMIT ALL;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_contacts_queue(p_order_desc boolean DEFAULT false) --Order not used but retained for sonsistency with get_contacts and use in hook
RETURNS TABLE (
  id uuid,
  name text,
  email text,
  gender public.gender_enum,
  age_bracket public.age_enum,
  phone text,
  street_address text,
  postcode text,
  region_id uuid,
  adults numeric,
  children_gt16 numeric,
  children_lt16 numeric,
  infant boolean,
  allergies boolean,
  vegetarian boolean,
  hallal boolean,
  status text,
  delayed_days numeric,
  duration_request integer,
  user_id uuid,
  owner_id uuid,
  notes text,
  created_at timestamp with time zone,
  referrer_code text,
  attended_at text
)
LANGUAGE plpgsql
SET "search_path" TO 'public'
SECURITY DEFINER --@debug to security invoker
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can view beneficiaries';
  END IF;
  RETURN QUERY 
  SELECT
    cq.id,
    cq.name,
    cq.email,
    cq.gender,
    cq.age_bracket,
    cq.phone,
    cq.street_address,
    cq.postcode,
    cq.region_id,
    cq.adults,
    cq.children_gt16,
    cq.children_lt16,
    cq.infant,
    cq.allergies,
    cq.vegetarian,
    cq.hallal,
    cq.status::text,
    cq.delayed_days,
    cq.duration_request,
    cq.user_id,
    cq.owner_id,
    cq.notes,
    cq.created_at,
    (SELECT e.code
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
     JOIN public.entities e ON e.id = up.entity_id
     WHERE cr.contact_id = cq.id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_code,
    cq.attended_at::text
  FROM public.contacts_queue as cq
  ORDER BY attended_at ASC;  
END;
$$;


CREATE OR REPLACE FUNCTION public."get_contact_duplicates"( --@add age and gender
    p_exact            boolean,
    p_email            text,
    p_phone            text,
    p_name             text,
    p_street_address   text,
    p_postcode         text
)
RETURNS TABLE (
    id              uuid,
    name            text,
    email           text,
    gender          public.gender_enum,
    age_bracket     public.age_enum,
    phone           text,
    street_address  text,
    postcode        text,
    region_id       uuid,
    status          text,
    user_id         uuid,
    owner_id        uuid,
    notes           text,
    created_at      timestamp with time zone
)
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can view beneficiaries';
    END IF;
    IF p_exact AND p_postcode IS NOT NULL THEN
        RETURN QUERY
        SELECT
            c.id,
            c.name,
            c.email,
            c.gender,
            c.age_bracket,
            c.phone,
            c.street_address,
            c.postcode,
            c.region_id,
            c.status::text,
            c.updated_by AS user_id,
            c.owner_id,
            c.notes,
            c.created_at
        FROM public.contacts AS c
        WHERE
            (p_email IS NOT NULL AND c.email = p_email) OR
            (p_phone IS NOT NULL AND c.phone = p_phone) OR
            (
                p_name IS NOT NULL
                AND p_street_address IS NOT NULL
                AND p_postcode IS NOT NULL
                AND c.name = p_name
                AND c.street_address = p_street_address
                AND c.postcode = p_postcode
            )
            AND c.status::text <> 'merged';
    END IF;
    IF p_exact AND p_postcode IS NULL THEN
        RETURN QUERY
        SELECT
            c.id,
            c.name,
            c.email,
            c.gender,
            c.age_bracket,
            c.phone,
            c.street_address,
            c.postcode,
            c.region_id,
            c.status::text,
            c.updated_by AS user_id,
            c.owner_id,
            c.notes,
            c.created_at
        FROM public.contacts AS c
        WHERE
            (
                    c.name ILIKE p_name || '%'
                    OR similarity(c.name, p_name) > 0.3   
            )
            AND c.status::text <> 'merged';
    ELSE
        RETURN QUERY
        SELECT
            c.id,
            c.name,
            c.email,
            c.gender,
            c.age_bracket,
            c.phone,
            c.street_address,
            c.postcode,
            c.region_id,
            c.status::text,
            c.updated_by AS user_id,
            c.owner_id,
            c.notes,
            c.created_at
        FROM public.contacts AS c
        WHERE
            p_postcode IS NOT NULL
            AND c.postcode = p_postcode
            AND (
                    c.name ILIKE p_name || '%'
                    OR similarity(c.name, p_name) > 0.3         
            )
            AND c.status::text <> 'merged';
    END IF;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."update_contact"( --@ add check on user_profile.is_active
  p_id    uuid DEFAULT NULL,
  p_name  text DEFAULT '',
  p_email text DEFAULT '',
  p_gender public.gender_enum DEFAULT NULL,
  p_age_bracket public.age_enum DEFAULT NULL,
  p_phone text DEFAULT '',
  p_address text DEFAULT '',
  p_postcode text DEFAULT '',
  p_region_id uuid DEFAULT NULL,
  p_adults numeric DEFAULT NULL,
  p_children_gt16 numeric DEFAULT NULL,
  p_children_lt16 numeric DEFAULT NULL,
  p_infant boolean DEFAULT NULL,
  p_allergies boolean DEFAULT NULL,
  p_vegetarian boolean DEFAULT NULL,
  p_hallal boolean DEFAULT NULL,
  p_status "public"."beneficiary_enum" DEFAULT 'inactive',
  p_delayed_days numeric DEFAULT 7,
  p_duration_request integer DEFAULT NULL,
  p_user_id uuid DEFAULT NULL,
  p_owner_id uuid DEFAULT NULL,
  p_notes text DEFAULT '',
  p_sensitive boolean DEFAULT false,
  p_pinned boolean DEFAULT false
)
RETURNS public.contacts
LANGUAGE plpgsql
SECURITY INVOKER 
SET "search_path" TO 'public'
AS $$
DECLARE
  --r jsonb;
  old_row jsonb; --for audit log
  new_row  public.contacts; --for audit log
  v_caller_role      text;
  v_caller_entity_id uuid;
  v_caller_region_id uuid;
  v_caller_division_id uuid;
  v_owner_id         uuid;
  v_creator_id       uuid;
  v_region_id        uuid;
  v_division_id      uuid;
  v_new_division_id  uuid;
  v_status           text;
  v_name             text; 
  v_email            text; 
  v_phone            text; 
  v_address          text; 
  v_postcode         text;
  v_owner_entity_id  uuid;
  v_open_days_count  integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can update beneficiaries';
  END IF;

  SELECT role::text, entity_id, region_id, division_id --@ check is_active for caller
  INTO v_caller_role, v_caller_entity_id, v_caller_region_id, v_caller_division_id
  FROM get_user_profile_info(auth.uid());

  IF v_caller_role IS NULL THEN
    RAISE EXCEPTION 'User profile not found';
  END IF;

  SELECT owner_id , created_by, region_id, status::text, name, email, phone, street_address, postcode
  INTO v_owner_id, v_creator_id, v_region_id, v_status, v_name, v_email, v_phone, v_address, v_postcode
  FROM contacts WHERE id = p_id;   

  SELECT entity_id, division_id
  INTO v_owner_entity_id, v_division_id
  FROM get_user_profile_info(v_owner_id); 

  IF v_caller_role IN ('admin', 'head') THEN
    NULL; 
  ELSIF v_caller_role = 'referrer' THEN
    IF p_status::text <> v_status AND NOT (v_status = 'inactive' AND p_status::text = 'pending') THEN
      RAISE EXCEPTION 'You can only change status from inactive to pending';
    END IF;
    IF p_name <> v_name OR p_region_id <> v_region_id THEN
      RAISE EXCEPTION 'Referrer cannot update name or region_id';
    END IF;

  ELSIF v_caller_role = 'associate' THEN
    IF v_caller_division_id <> v_division_id THEN
      RAISE EXCEPTION 'Your role can only edit records linked to your branch';
    END IF;
    IF p_name <> v_name OR p_email <> v_email OR p_region_id <> v_region_id OR p_status::text <> v_status THEN
      RAISE EXCEPTION 'Associates cannot update name, email, region_id, or status';
    END IF;

  ELSIF v_caller_role = 'specialist' THEN
    IF v_caller_entity_id <> v_owner_entity_id THEN
      RAISE EXCEPTION 'Your role can only edit records linked to your organisation';
    END IF;
    IF p_name <> v_name OR p_email <> v_email OR p_region_id <> v_region_id THEN
      RAISE EXCEPTION 'Specialists cannot update name, email or region_id';
    END IF;

  ELSIF v_caller_role = 'branch_manager' THEN
    IF v_caller_entity_id <> v_owner_entity_id THEN
      RAISE EXCEPTION 'Your role can only edit records linked to your organisation';
    END IF;
    IF p_region_id <> v_region_id THEN
      RAISE EXCEPTION 'Manager cannot update region_id';
    END IF;

  ELSIF v_caller_role = 'manager' THEN
    IF v_caller_region_id <> v_region_id THEN
      RAISE EXCEPTION 'Your role can only edit records from within your region';
    END IF;
    IF p_region_id <> v_region_id THEN
      RAISE EXCEPTION 'Manager cannot update region_id';
    END IF;

  ELSE
    -- Creator fallback (applies only if no explicit role matched)
    IF v_creator_id <> auth.uid() THEN
      RAISE EXCEPTION 'Only authorised users with a role can edit records';
    END IF;
    IF p_status::text <> v_status AND p_status::text <> 'pending'::text THEN
      RAISE EXCEPTION 'You can can only change status to pending';
    END IF;
    IF p_name <> v_name OR p_email <> v_email OR p_phone <> v_phone OR p_address <> v_address OR p_postcode <> v_postcode OR p_region_id <> v_region_id OR p_owner_id <> v_owner_id  THEN
      RAISE EXCEPTION 'You can can only modify notes, status, or branch';
    END IF;
  END IF;

  IF p_status::text = 'active' AND NOT v_status = 'active' THEN
    SELECT division_id
      INTO v_new_division_id
      FROM get_user_profile_info(p_owner_id); 
    SELECT COUNT(*) INTO v_open_days_count FROM public.division_open WHERE division_id = v_new_division_id AND is_open = true;
    IF v_open_days_count = 0 THEN
        RAISE EXCEPTION 'Branch is not currently active';
    END IF;
  END IF;

  SELECT row_to_json(c)
    INTO old_row
    FROM public.contacts c
    WHERE c.id = p_id;
  UPDATE "public"."contacts"
  SET name      = COALESCE(p_name, name), --COALESCE(p_name, name), --as NULL guard
      email     = COALESCE(p_email, email),
      gender    = COALESCE(p_gender, gender),
      age_bracket = COALESCE(p_age_bracket, age_bracket),
      phone     = COALESCE(p_phone, phone),
      street_address = COALESCE(p_address, street_address),
      postcode  = COALESCE(p_postcode, postcode),
      region_id = COALESCE(p_region_id, region_id),
      adults_count = COALESCE(p_adults, adults_count),
      children_gt16 = COALESCE(p_children_gt16, children_gt16),
      children_lt16 = COALESCE(p_children_lt16, children_lt16),
      infant = COALESCE(p_infant, infant),
      allergies = COALESCE(p_allergies, allergies),
      vegetarian = COALESCE(p_vegetarian, vegetarian),
      hallal    = COALESCE(p_hallal, hallal),
      notes     = COALESCE(p_notes, notes),
      status    = COALESCE(p_status, status),
      delayed_days = COALESCE(p_delayed_days, delayed_days),
      duration_request = COALESCE(p_duration_request, duration_request),
      updated_by= COALESCE(p_user_id, updated_by),
      owner_id  = COALESCE(p_owner_id, owner_id),
      updated_at = now()
  WHERE id = p_id
  RETURNING * INTO new_row;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Update failed';
  END IF;
  PERFORM handle_contact_note(p_id, p_notes, p_sensitive, p_pinned, p_user_id, p_user_id);  
  PERFORM log_audit_event('UPDATE', 'contacts', p_id, old_row, row_to_json(new_row)::jsonb);

  RETURN new_row;
-- EXCEPTION WHEN others THEN
--   RAISE;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."merge_contacts"(
    p_primary   uuid,
    p_secondary uuid
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER --@debug to invoker
SET "search_path" = 'public'
AS $$
DECLARE
    v_caller_role      text;
    v_caller_entity_id uuid;
    v_primary_owner_id uuid;
    v_secondary_owner_id uuid;
    v_primary_creator_id uuid;
    v_secondary_creator_id uuid;
    v_p_owner_entity_id uuid;
    v_s_owner_entity_id uuid;
    v_primary_status   beneficiary_enum;
    v_secondary_status beneficiary_enum;
    v_final_status     beneficiary_enum;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can merge contacts';
    END IF;

    SELECT role::text, entity_id
    INTO v_caller_role, v_caller_entity_id
    FROM get_my_profile();

    SELECT owner_id , created_by
    INTO v_primary_owner_id, v_primary_creator_id
    FROM contacts WHERE id = p_primary;

    SELECT owner_id, created_by
    INTO v_secondary_owner_id, v_secondary_creator_id
    FROM contacts WHERE id = p_secondary;

    SELECT entity_id
    INTO v_p_owner_entity_id
    FROM get_user_profile_info(v_primary_owner_id);

    SELECT entity_id
    INTO v_s_owner_entity_id
    FROM get_user_profile_info(v_secondary_owner_id);

    IF v_caller_role IN ('admin', 'head') THEN
    ELSE
      IF v_caller_role NOT IN ('manager', 'branch_manager', 'specialist', 'referrer') THEN
        RAISE EXCEPTION 'Only head, managers, branch managers, specialists and referrers can merge contacts';
      END IF;
      IF (v_primary_creator_id <> auth.uid() OR v_secondary_creator_id <> auth.uid()) OR
      (v_p_owner_entity_id <> v_caller_entity_id OR v_s_owner_entity_id <> v_caller_entity_id)  THEN
        RAISE EXCEPTION 'Contacts must be linked to your organisation unless you are an admin and head';
      END IF;
    END IF;

    SELECT status INTO v_primary_status
      FROM contacts WHERE id = p_primary
      FOR UPDATE;

    SELECT status INTO v_secondary_status
      FROM contacts WHERE id = p_secondary
      FOR UPDATE;

    v_final_status := CASE
        WHEN v_primary_status = 'active'::beneficiary_enum
          OR v_secondary_status = 'active'::beneficiary_enum
          THEN 'active'::beneficiary_enum
        WHEN v_primary_status = 'pending'::beneficiary_enum
          OR v_secondary_status = 'pending'::beneficiary_enum
          THEN 'pending'::beneficiary_enum
        WHEN v_primary_status = 'inactive'::beneficiary_enum
          OR v_secondary_status = 'inactive'::beneficiary_enum
          THEN 'inactive'::beneficiary_enum
        WHEN v_primary_status = 'banned'::beneficiary_enum
          OR v_secondary_status = 'banned'::beneficiary_enum
          THEN 'banned'::beneficiary_enum
        ELSE 'merged'::beneficiary_enum
    END;

    UPDATE contacts_referrer SET contact_id = p_primary
      WHERE contact_id = p_secondary;

    UPDATE contacts_allotment SET contact_id = p_primary
      WHERE contact_id = p_secondary;

    UPDATE calendar SET beneficiary_id = p_primary
      WHERE beneficiary_id = p_secondary;

    UPDATE calendar SET pic_id = p_primary
      WHERE pic_id = p_secondary;

    UPDATE notifications SET contact_id = p_primary
      WHERE contact_id = p_secondary;

    UPDATE contacts_notes SET contact_id = p_primary
      WHERE contact_id = p_secondary;

    IF v_final_status <> v_primary_status THEN
        UPDATE contacts
           SET status = v_final_status
         WHERE id = p_primary;
    END IF;
    UPDATE contacts
       SET status = 'merged'::beneficiary_enum
     WHERE id = p_secondary;
    RETURN;
END;
$$;



CREATE OR REPLACE FUNCTION "public"."delete_contact"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
  -- r                  jsonb;
  old_row            jsonb; --for audit_log
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can delete contacts';
  END IF;

  SELECT row_to_json(c)::jsonb
  INTO old_row
  FROM public.contacts c
  WHERE c.id = p_id;

  DELETE FROM "public"."contacts"
  WHERE id = p_id;

  IF NOT FOUND THEN
    IF NOT EXISTS (SELECT 1 FROM public.contacts WHERE id = p_id) THEN
      RAISE EXCEPTION 'Record not found';
    ELSE
      RAISE EXCEPTION 'You do not have the required privilages to complete this action. Associates can only delete those within their branch. Other users can only delete within their organisation. Contact your administrator if you wish to proceed in deleting this record';
    END IF;
  END IF;
  --RETURNING jsonb_build_object('success', true) INTO r;
  PERFORM log_audit_event('DELETE', 'contacts', p_id, old_row, NULL);
RETURN TRUE;
-- EXCEPTION WHEN others THEN
--   RAISE;
END;
$$;


--Contact availability preferences
CREATE OR REPLACE FUNCTION public."get_contact_days"("p_contact_id" "uuid")
RETURNS TABLE (
    day_of_week numeric,
    is_available boolean
)
LANGUAGE sql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
  SELECT day_of_week, is_available
  FROM public.contacts_days
  WHERE contact_id = p_contact_id;
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_contact_days"(
    p_contact_id uuid,
    p_day_of_week numeric,
    p_available boolean
) RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  INSERT INTO public.contacts_days (contact_id, day_of_week, is_available)
    VALUES (p_contact_id, p_day_of_week, p_available)
  ON CONFLICT (contact_id, day_of_week) DO UPDATE
  SET is_available = EXCLUDED.is_available;
END;
$$;


CREATE OR REPLACE FUNCTION public."delete_contact_days"("p_contact_id" "uuid")
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  DELETE FROM public.contacts_days
  WHERE contact_id = p_contact_id;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public."delete_contact_day_single"("p_id" "uuid")
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  DELETE FROM public.contacts_days
  WHERE id = p_id;
  RETURN FOUND;
END;
$$;

--Referrer rating
CREATE OR REPLACE FUNCTION "public"."create_referrer_rating"(
  p_referrer_id uuid,
  p_contact_id uuid,
  p_rate_screening numeric,
  p_rate_support numeric,
  p_rate_inform numeric,
  p_rate_enumeration numeric,
  p_note text,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  new_id uuid;
  v_caller_role text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can rate referrers';
  END IF;

  SELECT role::text
    INTO v_caller_role
    FROM get_user_profile_info(auth.uid());

  IF v_caller_role IN ('admin', 'head', 'manager', 'branch_manager', 'specialist') THEN
    NULL;
  ELSIF v_caller_role IN ('referrer', 'associate') THEN
    RAISE EXCEPTION 'You can not rate referrers';
  END IF;
  IF EXISTS ( SELECT 1 FROM public.referrer_rating WHERE referrer_id = p_referrer_id AND contact_id = p_contact_id AND created_by = p_created_by) THEN
    RAISE EXCEPTION 'You can only rate once per referrer-contact pair. Edit your existing rating on the referrer rating page';
  END IF;
  INSERT INTO public.referrer_rating (referrer_id, contact_id, rate_screening, rate_support, rate_inform, rate_enumeration, note, created_by, created_at)
  VALUES (p_referrer_id, p_contact_id, p_rate_screening, p_rate_support, p_rate_inform, p_rate_enumeration, p_note, p_created_by, now())
  RETURNING id INTO new_id;
  RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."update_referrer_rating"(
  p_id uuid,
  p_referrer_id uuid,
  p_contact_id uuid,
  p_rate_screening numeric,
  p_rate_support numeric,
  p_rate_inform numeric,
  p_rate_enumeration numeric,
  p_note text,
  p_updated_by uuid
) RETURNS boolean
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  v_caller_role text;
  v_created_by uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can update ratings';
  END IF;

  SELECT role::text INTO v_caller_role
    FROM get_user_profile_info(auth.uid());

  IF v_caller_role IN ('referrer', 'associate') THEN
    RAISE EXCEPTION 'You can not rate referrers';
  END IF;
  
  SELECT created_by INTO v_created_by
    FROM public.referrer_rating
    WHERE referrer_id = p_referrer_id AND contact_id = p_contact_id;

  IF v_created_by != p_updated_by THEN
    RAISE EXCEPTION 'You can only update ratings that you created';
  END IF;

  UPDATE public.referrer_rating
  SET rate_screening = COALESCE(p_rate_screening, rate_screening),
      rate_support = COALESCE(p_rate_support, rate_support),
      rate_inform = COALESCE(p_rate_inform, rate_inform),
      rate_enumeration = COALESCE(p_rate_enumeration, rate_enumeration),
      note = COALESCE(p_note, note),
      updated_at = now()
  WHERE id = p_id AND created_by = p_updated_by;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have permission to edit this rating';
  END IF;
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public."get_referrer_ratings"(p_referrer_id uuid)
RETURNS TABLE (
  id text,
  referrer_id text,
  is_referrer boolean,
  contact_id text,
  rater_id text,
  rate_screening numeric,
  rate_support numeric,
  rate_inform numeric,
  rate_enumeration numeric,
  note text,
  created_at timestamptz,
  updated_at timestamptz
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  v_referrer boolean := false;
BEGIN
  SELECT role = 'referrer' 
  INTO v_referrer
  FROM get_user_profile_info(p_referrer_id);

  IF EXISTS (SELECT 1 FROM public.referrer_rating rr WHERE rr.referrer_id = p_referrer_id) AND v_referrer THEN
    RETURN QUERY
    SELECT rr.id::text, rr.referrer_id::text, v_referrer as is_referrer, rr.contact_id::text, rr.created_by::text AS rater_id, rr.rate_screening, rr.rate_support, rr.rate_inform,
    rr.rate_enumeration, rr.note, rr.created_at, rr.updated_at
    FROM public.referrer_rating rr
    CROSS JOIN LATERAL get_user_profile_info(rr.referrer_id) up
    WHERE rr.referrer_id = p_referrer_id AND up.role = 'referrer';
  ELSE
    RETURN QUERY VALUES('', p_referrer_id::text, v_referrer, '', '', 0.0, 0.0, 0.0, 0.0, '', now(), now());
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public."get_referrer_rating_ave"("p_caller_region_id" "uuid")
RETURNS TABLE (
  referrer_id uuid,
  entity_name text,
  referrer_name text,
  rate_screening numeric,
  rate_support numeric,
  rate_inform numeric,
  rate_enumeration numeric,
  last_rating date
)
LANGUAGE sql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
  SELECT 
      rr.referrer_id,
      entities.name AS entity_name,
      up.full_name AS referrer_name,
      COALESCE(AVG(rate_screening), 0) AS rate_screening,
      COALESCE(AVG(rate_support), 0) AS rate_support,
      COALESCE(AVG(rate_inform), 0) AS rate_inform,
      COALESCE(AVG(rate_enumeration), 0) AS rate_enumeration,
      MAX(rr.created_at)::date AS last_rating
    FROM public.referrer_rating rr
    JOIN user_profiles up ON up.user_id = rr.referrer_id
    JOIN entities ON entities.id = up.entity_id
    WHERE up.region_id = p_caller_region_id AND up.role::text = 'referrer'
    GROUP BY rr.referrer_id, entities.name, up.full_name;
$$;


CREATE OR REPLACE FUNCTION public."get_referrer_rating_ave"("p_caller_region_id" "uuid")
RETURNS TABLE (
  referrer_id uuid,
  entity_name text,
  referrer_name text,
  rate_screening numeric,
  rate_support numeric,
  rate_inform numeric,
  rate_enumeration numeric,
  last_rating date
)
LANGUAGE sql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
  SELECT
      rr.referrer_id,
      entities.name AS entity_name,
      up.full_name AS referrer_name,
      COALESCE(AVG(rate_screening), 0) AS rate_screening,
      COALESCE(AVG(rate_support), 0) AS rate_support,
      COALESCE(AVG(rate_inform), 0) AS rate_inform,
      COALESCE(AVG(rate_enumeration), 0) AS rate_enumeration,
      MAX(rr.created_at)::date AS last_rating
    FROM public.referrer_rating rr
    CROSS JOIN LATERAL get_user_profile_info(rr.referrer_id) up
    JOIN entities ON entities.id = up.entity_id
    WHERE up.region_id = p_caller_region_id AND up.role::text = 'referrer'
    GROUP BY rr.referrer_id, entities.name, up.full_name;
$$;

CREATE OR REPLACE FUNCTION "public"."delete_referrer_rating"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can delete services';
  END IF;
  DELETE FROM public.referrer_rating
  WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have the required privilages to complete this action';
  END IF;
  RETURN FOUND;
END;
$$;


-- Core referral system logic - notifications, allotment and clean-up
--
--
----
------
------
--------
--------
CREATE OR REPLACE FUNCTION public."perform_status_notifications"(p_contact_id uuid, p_contact_name text, p_owner_id uuid, p_owner_entity_id uuid, p_caller_id uuid, p_new_status text, p_postcode text)
RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
    v_division_id uuid;
    v_div_name text;
    v_fee numeric;
    v_referrer_name text;
    v_updater_role text;
    v_notify_role text;
    v_allotment_details text := '';
    v_currency text;
BEGIN
  SELECT d.id, d.name INTO v_division_id, v_div_name FROM public.divisions d WHERE d.manager_id = p_owner_id;

  SELECT setting_value::numeric INTO v_fee 
  FROM public.division_settings 
  WHERE division_id = v_division_id AND setting_key::text = 'fee';

  SELECT currency_symbol INTO v_currency
  FROM public.countries c
  JOIN entities e ON e.country_id = c.id
  JOIN divisions d ON d.entity_id = e.id
  WHERE d.id = v_division_id;

  SELECT full_name, role::text INTO v_referrer_name , v_updater_role
  FROM get_user_profile_info(p_caller_id);
  -- WHERE user_id = p_caller_id;

  SELECT setting_value::text INTO v_notify_role
  FROM public.entity_settings
  WHERE entity_id = p_owner_entity_id AND setting_key = 'contact_notify';

  IF p_new_status = 'pending' THEN
    IF v_updater_role = 'referrer' THEN
      INSERT INTO public.notifications (
          contact_id,
          org_role,
          type,
          title,
          message,
          created_at
      ) VALUES (
          p_contact_id,
          v_notify_role,
          'referral'::notification_type_enum,
          'New referral',
          CASE WHEN v_div_name IS NOT NULL THEN v_referrer_name || ' has referred ' || p_contact_name || ' to ' || v_div_name 
              WHEN p_postcode != '' AND v_div_name IS NULL THEN v_referrer_name || ' has referred ' || p_contact_name || ' to the food bank nearest to ' || p_postcode
              ELSE v_referrer_name || ' has referred ' || p_contact_name
          END,
          now()
        );
    END IF;
  END IF;
  IF p_new_status = 'active' THEN
    SELECT string_agg(to_char(ca.date, 'Day, DD Mon YYYY') || ' at ' || to_char(ca.time, 'HH24:MI'), ', ')
    INTO v_allotment_details
    FROM public.contacts_allotment ca
    WHERE ca.contact_id = p_contact_id AND ca.date > now()::date;
    INSERT INTO public.notifications (contact_id, org_role, type, title, message, created_at)
    VALUES (
      p_contact_id,
      'referrer',
      'ref_decision',
      CASE WHEN p_new_status = 'active' THEN 'Referral approved' ELSE 'Referral declined' END,
      p_contact_name || CASE WHEN p_new_status = 'active' AND v_fee = 0 THEN ' approved. Assigned to ' || 
          COALESCE(v_div_name, 'division not assigned - contact the organisation head') || '. Attend on: ' || 
          COALESCE(v_allotment_details, 'no dates assigned - contact the branch manager') 
        WHEN p_new_status = 'active' AND v_fee > 0 THEN ' approved. Assigned to ' || 
          COALESCE(v_div_name, 'division not assigned - contact the organisation head') || '. Fee payable: ' || v_currency || v_fee || 
          '. Attend on: ' || COALESCE(v_allotment_details, 'no dates assigned - contact the branch manager') 
        ELSE ' has been declined.' END,
      now()
      );
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public."perform_allotments"(
    p_contact_id      uuid,
    p_division_id     uuid,
    p_allotment_weeks int,
    p_exclusion_weeks int,
    p_frequency       int,
    p_delayed_days    int,
    p_duration_request int
)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = 'public'
AS $$
DECLARE
    v_now            timestamptz := now();
    v_start_date     date       := (date_trunc('day', v_now)::date)
                                   + COALESCE(p_delayed_days, 7)::int * interval '1 day';
    v_clamped_freq   int := p_frequency;
    v_last_allotment timestamptz;
    v_weeks_diff     float;
    v_visit_num_offset int := 0;
    week_index       int := 0;       
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.contacts_days WHERE contact_id = p_contact_id AND updated_at < now() - INTERVAL '1 week') THEN
            v_clamped_freq := 1;
        END IF;
    IF EXISTS (SELECT 1
               FROM public.contacts_allotment
               WHERE contact_id = p_contact_id) THEN

        SELECT MAX(date)
          INTO v_last_allotment
          FROM public.contacts_allotment
          WHERE contact_id = p_contact_id AND type::text = 'referral' AND attended = true;

        IF v_last_allotment IS NOT NULL
           AND v_last_allotment <= v_now THEN
            -- v_weeks_diff := extract(week from (v_now::date - v_last_allotment::date));
            v_weeks_diff := (v_now::date - v_last_allotment::date) / 7.0;
            IF v_weeks_diff < p_exclusion_weeks THEN
                RAISE EXCEPTION
                    'Exclusion period is % weeks. There are % weeks remaining',
                    p_exclusion_weeks,
                    v_weeks_diff;
            END IF;
        END IF;
    END IF;
    IF p_duration_request IS NOT NULL AND p_duration_request > 0 THEN
      p_allotment_weeks := p_duration_request;
    END IF;

    WHILE week_index < p_allotment_weeks LOOP
        WITH week_start AS (
            SELECT v_start_date + (week_index * 7) * interval '1 day' AS d
        ),
        week_dates AS (
            SELECT d + i * interval '1 day'                                 AS candidate_date,
                   extract(dow from d + i * interval '1 day')::int          AS dow
            FROM generate_series(0,6) i,
                 week_start
        ),
        contact_has_days AS (
            SELECT EXISTS(SELECT 1 FROM public.contacts_days WHERE contact_id = p_contact_id) AS has_rows
        ),
        valid AS (
            SELECT wd.candidate_date,
                   wd.dow,
                   COALESCE(divo.open_time, time '09:00') AS open_time --,
            FROM week_dates wd
            LEFT JOIN public.contacts_days cd
                 ON cd.contact_id = p_contact_id
                AND cd.day_of_week = wd.dow
            CROSS JOIN contact_has_days ch
            JOIN public.division_open divo
                 ON divo.division_id = p_division_id
                AND divo.day_of_week = wd.dow
                AND divo.is_open
            LEFT JOIN public.division_closed dc
                 ON dc.division_id = p_division_id
                AND date_trunc('day', dc.date) = date_trunc('day', wd.candidate_date)
            LEFT JOIN public.contacts_allotment callot
                 ON callot.contact_id = p_contact_id
                AND date_trunc('day', callot.date) = date_trunc('day', wd.candidate_date)
            WHERE dc.id IS NULL          -- not a closed date
              AND callot.id IS NULL      -- no existing allotment on that day
              AND (ch.has_rows = false OR cd.is_available = true)   -- respect availability if any
        ),
        ranked AS (
            SELECT candidate_date,
                   open_time,
                   ROW_NUMBER() OVER (ORDER BY candidate_date) AS rn
            FROM valid
        ),

        fallback AS (
            SELECT candidate_date,
                   open_time,
                   1 AS rn
            FROM (
                SELECT wd.candidate_date,
                       COALESCE(divo.open_time, time '09:00') AS open_time,
                       abs(extract(epoch from (wd.candidate_date - v_start_date))) AS diff 
                FROM week_dates wd
                LEFT JOIN public.contacts_days cd
                     ON cd.contact_id = p_contact_id
                    AND cd.day_of_week = wd.dow
                CROSS JOIN contact_has_days ch
                JOIN public.division_open divo
                     ON divo.division_id = p_division_id
                    AND divo.day_of_week = wd.dow
                    AND divo.is_open
                LEFT JOIN public.division_closed dc
                     ON dc.division_id = p_division_id
                    AND date_trunc('day', dc.date) = date_trunc('day', wd.candidate_date)
                LEFT JOIN public.contacts_allotment callot
                     ON callot.contact_id = p_contact_id
                    AND date_trunc('day', callot.date) = date_trunc('day', wd.candidate_date)
                WHERE dc.id IS NULL
                  AND callot.id IS NULL
                  AND (ch.has_rows = false OR cd.is_available = true)
            ) sub
            ORDER BY diff
            LIMIT 1
        ),
        to_insert AS (
            SELECT candidate_date,
                   open_time,
                   rn
            FROM ranked
            UNION ALL
            SELECT candidate_date,
                   open_time,
                   rn
            FROM fallback
            WHERE NOT EXISTS (SELECT 1 FROM ranked)
        )
        INSERT INTO public.contacts_allotment
            (contact_id, division_id, date, time, visit_num, type, updated_at)
        SELECT p_contact_id,
            p_division_id,
            candidate_date::date,
            open_time,
            rn + v_visit_num_offset,
            'referral'::allotment_type_enum,
            v_now
        FROM (
            SELECT candidate_date,
                open_time,
                rn
            FROM to_insert
        ) sub
        WHERE rn <= v_clamped_freq;

        SELECT MAX(visit_num) INTO v_visit_num_offset FROM contacts_allotment WHERE contact_id = p_contact_id AND date >= v_start_date;
        week_index := week_index + 1;
    END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public."handle_contact_status"()
RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
    v_entity_id uuid;
    v_division_id uuid;
    v_notify_role text;
    v_recent_referrer_id uuid;
    v_note_text text;
    v_allotment_weeks integer;
    v_exclusion_weeks integer;
    v_frequency integer;
    v_open_days_count integer;
BEGIN

    SELECT u.entity_id, u.division_id INTO v_entity_id, v_division_id
    FROM get_user_profile_info(NEW.owner_id) u;
    -- WHERE u.user_id = NEW.owner_id;

    SELECT setting_value::text INTO v_notify_role
    FROM public.entity_settings
    WHERE entity_id = v_entity_id AND setting_key::text = 'contact_notify';

    IF (TG_OP = 'INSERT' AND NEW.status = 'pending'::beneficiary_enum) THEN
        INSERT INTO public.contacts_referrer (contact_id, referrer_id, division_id, first_referred_by, message, created_at, updated_at)
            VALUES (NEW.id, NEW.created_by, v_division_id, NEW.created_by, NEW.notes, now(), now());
        PERFORM public.perform_status_notifications(NEW.id, NEW.name, NEW.owner_id, v_entity_id, NEW.created_by, NEW.status::text, NEW.postcode);

    ELSIF (TG_OP = 'INSERT' AND NEW.status = 'active'::beneficiary_enum) THEN
    --Comment: Role based guard in update contact
      SELECT COUNT(*) INTO v_open_days_count FROM public.division_open WHERE division_id = v_division_id AND is_open = true;
        IF v_open_days_count = 0 THEN
            RAISE EXCEPTION 'Branch is not currently active';
        END IF;

      INSERT INTO public.contacts_referrer (contact_id, referrer_id, division_id, first_referred_by, approved_at, approved_by, message, created_at, updated_at)
            VALUES (NEW.id, NEW.created_by, v_division_id, NEW.created_by, now(), NEW.created_by, NEW.notes, now(), now());

      IF v_division_id IS NOT NULL THEN
                SELECT setting_value::int INTO v_allotment_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'allotment_weeks';
                SELECT setting_value::int INTO v_exclusion_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'exclusion_weeks';
                SELECT setting_value::int INTO v_frequency FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'frequency';

                IF v_allotment_weeks IS NOT NULL AND v_allotment_weeks > 0 AND v_exclusion_weeks IS NOT NULL AND v_frequency IS NOT NULL THEN
                    PERFORM public.perform_allotments(NEW.id, v_division_id, v_allotment_weeks, v_exclusion_weeks, v_frequency,  COALESCE(NEW.delayed_days, 7)::int, NEW.duration_request::int);                
      END IF;
    END IF;

    ELSIF (TG_OP = 'UPDATE') THEN
        IF (OLD.status = 'inactive'::beneficiary_enum AND NEW.status = 'pending'::beneficiary_enum) THEN
            INSERT INTO public.contacts_referrer (contact_id, referrer_id, division_id, first_referred_by, message, created_at, updated_at)
                VALUES (NEW.id, NEW.updated_by, v_division_id, NEW.created_by, NEW.notes, now(), now());

            PERFORM public.perform_status_notifications(NEW.id, NEW.name, NEW.owner_id, v_entity_id, NEW.updated_by, NEW.status::text, NEW.postcode);

        ELSIF (OLD.status = 'pending'::beneficiary_enum AND NEW.status = 'active'::beneficiary_enum) THEN
          SELECT COUNT(*) INTO v_open_days_count FROM public.division_open WHERE division_id = v_division_id AND is_open = true;
          IF v_open_days_count = 0 THEN
              RAISE EXCEPTION 'Branch is not currently active';
          END IF;
            SELECT id INTO v_recent_referrer_id
            FROM public.contacts_referrer
            WHERE contact_id = NEW.id
            ORDER BY created_at DESC
            LIMIT 1;
            IF v_recent_referrer_id IS NOT NULL THEN
                SELECT note INTO v_note_text
                FROM public.contacts_notes
                WHERE contact_id = NEW.id AND created_at = NEW.updated_at
                LIMIT 1;

                UPDATE "public"."contacts_referrer"
                SET
                    division_id = COALESCE(division_id, v_division_id),
                    approved_by = COALESCE(approved_by, NEW.updated_by),
                    approved_at = COALESCE(approved_at, now()),
                    updated_at = now(),
                    message = v_note_text
                WHERE id = v_recent_referrer_id;
            END IF;

            IF EXISTS (SELECT 1 FROM public.contacts_allotment WHERE contact_id = NEW.id AND date > now()::date) THEN
                RETURN NEW;
            END IF;

            IF v_division_id IS NOT NULL THEN
                SELECT setting_value::int INTO v_allotment_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'allotment_weeks';
                SELECT setting_value::int INTO v_exclusion_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'exclusion_weeks';
                SELECT setting_value::int INTO v_frequency FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'frequency';

                IF v_allotment_weeks IS NOT NULL AND v_allotment_weeks > 0 AND v_exclusion_weeks IS NOT NULL AND v_frequency IS NOT NULL THEN
                    PERFORM public.perform_allotments(NEW.id, v_division_id, v_allotment_weeks, v_exclusion_weeks, v_frequency,  COALESCE(NEW.delayed_days, 7)::int, NEW.duration_request::int);
                    PERFORM public.perform_status_notifications(NEW.id, NEW.name, NEW.owner_id, v_entity_id, NEW.updated_by, NEW.status::text, NEW.postcode);
                END IF;
            END IF;

        ELSIF (OLD.status = 'inactive'::beneficiary_enum AND NEW.status = 'active'::beneficiary_enum) THEN
        --Comment: Role based guard in update contact
          SELECT COUNT(*) INTO v_open_days_count FROM public.division_open WHERE division_id = v_division_id AND is_open = true;
          IF v_open_days_count = 0 THEN
              RAISE EXCEPTION 'Branch is not currently active';
          END IF;
          INSERT INTO public.contacts_referrer (contact_id, referrer_id, division_id, first_referred_by, approved_at, approved_by, message, created_at, updated_at)
            VALUES (NEW.id, NEW.updated_by, v_division_id, NEW.created_by, now(), NEW.created_by, NEW.notes, now(), now());

            IF EXISTS (SELECT 1 FROM public.contacts_allotment WHERE contact_id = NEW.id AND date > now()::date) THEN
                RETURN NEW;
            END IF;

            IF v_division_id IS NOT NULL THEN
                SELECT setting_value::int INTO v_allotment_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'allotment_weeks';
                SELECT setting_value::int INTO v_exclusion_weeks FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'exclusion_weeks';
                SELECT setting_value::int INTO v_frequency FROM public.division_settings WHERE division_id = v_division_id AND setting_key::text = 'frequency';

                IF v_allotment_weeks IS NOT NULL AND v_allotment_weeks > 0 AND v_exclusion_weeks IS NOT NULL AND v_frequency IS NOT NULL THEN
                    PERFORM public.perform_allotments(NEW.id, v_division_id, v_allotment_weeks, v_exclusion_weeks, v_frequency,  COALESCE(NEW.delayed_days, 7)::int, NEW.duration_request::int);
                END IF;
            END IF;
        END IF;
          
        --Comment: Change to inactive handled separately in handle_allotment_complete
    END IF;
    RETURN NEW;
END;
$$;
--------
--------
------
----
--
--

-- Contact notes
--@secret created using select vault.create_secret('xyz123', 'note_encrypt', 'Encryption key for notes marked as sensitive');
CREATE OR REPLACE FUNCTION "public"."handle_contact_note"(
	p_id uuid,
	p_note text, 
	p_sensitive boolean, 
	p_pinned boolean, 
	p_created_by uuid, 
	p_updated_by uuid
	
) RETURNS BOOLEAN
LANGUAGE "plpgsql" SECURITY DEFINER --@required for accessing vault.decrypted_secrets
SET "search_path" TO 'public', 'extensions'
AS $$
DECLARE
  v_secret bytea;
  v_note_encrypted bytea;
  v_note_encry_text text;
BEGIN
  IF auth.uid() IS NULL THEN --@@@ add role level checks for encryption-decryption
    RAISE EXCEPTION 'Only authenticated users can mark as sensitive';
  END IF;
  IF (p_note IS NOT NULL) THEN
    IF p_sensitive THEN
      SELECT dc.secret::bytea INTO v_secret
      FROM vault.decrypted_secrets dc
      WHERE dc.name = 'note_encrypt'
      ORDER by dc.created_at DESC 
      LIMIT 1;
      v_note_encrypted := encrypt(p_note::bytea, v_secret, 'aes');
      v_note_encry_text := encode(v_note_encrypted, 'base64'); --replace(encode(v_note_encrypted, 'base64'), E'\n', '');
    END IF;
    INSERT INTO "public"."contacts_notes" (
      "contact_id",
      "note",
      "is_sensitive",
      "is_pinned",
      "created_by",
      "updated_by"
    ) VALUES (
      p_id,
      CASE WHEN p_sensitive THEN v_note_encry_text ELSE p_note END,
      p_sensitive,
      p_pinned,
      p_created_by,
      p_updated_by
    );
  END IF;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_note_sensitive"("p_id" "uuid", "p_v" boolean) RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY DEFINER --@required for accessing vault.decrypted_secrets
  SET "search_path" TO 'public', 'extensions'
  AS $$
DECLARE
  v_caller_role text;
  v_secret bytea;
  v_sensitive boolean;
  v_note text;
  v_note_encrypted bytea;
  v_note_encry_text text := NULL;
BEGIN
    IF auth.uid() IS NULL THEN --@@@ add role level checks for encryption-decryption
      RAISE EXCEPTION 'Only authenticated users can mark as sensitive';
    END IF;

    SELECT role::text INTO v_caller_role
      FROM public.user_profiles
      WHERE user_id = auth.uid();

    SELECT cn.is_sensitive, cn.note INTO v_sensitive, v_note
      FROM public.contacts_notes cn
      WHERE cn.id = p_id;    
    SELECT dc.secret::bytea INTO v_secret
      FROM vault.decrypted_secrets dc
      WHERE dc.name = 'note_encrypt'
      ORDER by dc.created_at DESC 
      LIMIT 1;
    IF NOT v_sensitive AND p_v AND v_note IS NOT NULL THEN
      v_note_encrypted := encrypt(v_note::bytea, v_secret, 'aes');
      v_note_encry_text := encode(v_note_encrypted, 'base64'); --replace(encode(v_note_encrypted, 'base64'), E'\n', '');
    END IF;
    IF v_sensitive AND NOT p_v AND v_note IS NOT NULL THEN
      v_note_encry_text := convert_from(decrypt(decode(v_note, 'base64'), v_secret, 'aes'), 'UTF8');
    END IF;
    IF v_caller_role NOT IN ('admin', 'head', 'manager', 'branch_manager', 'specialist') THEN
      RAISE EXCEPTION 'Referrers and associates can not mark notes as sensitive';
    END IF;
    UPDATE public.contacts_notes
       SET is_sensitive = p_v,
        note = COALESCE(v_note_encry_text, note),
        updated_at = now(), 
        updated_by = auth.uid()
     WHERE id = p_id;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_note_pinned"("p_id" "uuid", "p_v" boolean) RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY INVOKER
  SET "search_path" TO 'public'
  AS $$
DECLARE
  -- v_caller_role text; --@Add role guard exception
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark as pinned  ';
    END IF;

    -- SELECT role::text
    -- INTO v_caller_role
    -- FROM public.user_profiles
    -- WHERE user_id = auth.uid();

    UPDATE public.contacts_notes
       SET is_pinned = p_v,
        updated_at = now(),
        updated_by = auth.uid()
     WHERE id = p_id;
    RETURN FOUND;
END;
$$;


--@secret created using select vault.create_secret('xyz123', 'note_encrypt', 'Encryption key for notes marked as sensitive');
CREATE OR REPLACE FUNCTION "public"."get_contact_notes"(p_contact_id uuid)
RETURNS TABLE (
  id uuid,
  note text,
  sensitive boolean,
  pinned boolean,
  created_by uuid,
  creator_name text,
  created_at timestamp with time zone
)
LANGUAGE plpgsql
SECURITY DEFINER 
SET "search_path" TO 'public', 'extensions'
AS $$
DECLARE
  v_role text;
  v_secret varchar;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can view beneficiaries';
  END IF;
  SELECT up.role::text INTO v_role
  FROM public.get_my_profile() up;

  SELECT dc.secret INTO v_secret
  FROM vault.decrypted_secrets dc
  WHERE name = 'note_encrypt'
  ORDER by dc.created_at DESC 
  LIMIT 1;
  
  RETURN QUERY
  SELECT
    cn.id,
    CASE WHEN cn.is_sensitive AND (v_role NOT IN ('referrer', 'associate') OR cn.created_by = auth.uid()) THEN convert_from(decrypt(decode(cn.note, 'base64'), v_secret::bytea, 'aes'), 'UTF8') ELSE cn.note END,
    cn.is_sensitive AS sensitive,
    cn.is_pinned AS pinned,
    cn.created_by,
    up.full_name,
    cn.created_at
  FROM public.contacts_notes cn
  CROSS JOIN LATERAL get_user_profile_info(cn.created_by) up 
  WHERE cn.contact_id = p_contact_id
  ORDER BY cn.is_pinned DESC, cn.created_at DESC;
END;
$$;


CREATE OR REPLACE FUNCTION public.delete_contact_note(p_note_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  DELETE FROM public.contacts_notes
  WHERE id = p_note_id;
  RETURN FOUND;
END;
$$;


CREATE OR REPLACE FUNCTION "public"."get_allotment"(p_contact_id uuid)
RETURNS TABLE (
  allotment_id uuid,
  division_id uuid,
  referrer_id uuid,
  referrer_org text,
  referrer_code text,
  referrer_name text,
  approver_org text,
  approver_name text,
  "date" date,
  visit_num numeric,
  attended boolean,
  serving boolean,
  served boolean,
  visit_type public.allotment_type_enum,
  updated_at timestamp with time zone
)
LANGUAGE plpgsql
SECURITY DEFINER
SET "search_path" TO 'public'
AS $$
BEGIN
  RETURN QUERY
  SELECT
    ca.id, ca.division_id,
    (SELECT cr.referrer_id
     FROM public.contacts_referrer cr
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_id,
    (SELECT e.name
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
     JOIN public.entities e ON up.entity_id = e.id
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_org,
    (SELECT e.code
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
     JOIN public.entities e ON up.entity_id = e.id
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_code,
    (SELECT up.full_name
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS referrer_name,
    (SELECT e.name
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.approved_by) up ON TRUE
     JOIN public.entities e ON up.entity_id = e.id
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS approver_org,
    (SELECT up.full_name
     FROM public.contacts_referrer cr
     JOIN LATERAL get_user_profile_info(cr.approved_by) up ON TRUE
     WHERE cr.contact_id = p_contact_id
     ORDER BY cr.updated_at DESC
     LIMIT 1) AS approver_name,
    ca.date,
    ca.visit_num,
    ca.attended,
    ca.serving,
    ca.served,
    ca.type,
    ca.updated_at
  FROM public.contacts_allotment ca
  WHERE ca.contact_id = p_contact_id
  ORDER BY ca.date ASC;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."insert_allotment_discretionary"(
  "p_contact_id" uuid DEFAULT NULL, 
  "p_user_id" uuid DEFAULT NULL,
  "p_date" timestamp with time zone DEFAULT now(), 
  "p_type" allotment_type_enum DEFAULT 'drop_in'::allotment_type_enum,
  "p_note" text DEFAULT ''
  ) RETURNS uuid
LANGUAGE "plpgsql" SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
  v_caller_role text;
  v_caller_division_id uuid;
  v_owner_division_id uuid;
  v_division_out uuid;
  v_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can add allotments';
  END IF;

  SELECT cup.role::text, cup.division_id 
  INTO v_caller_role, v_caller_division_id
  FROM get_user_profile_info(auth.uid()) cup;

  SELECT oup.division_id
  INTO v_owner_division_id
  FROM contacts c
  CROSS JOIN LATERAL get_user_profile_info(c.owner_id) oup
  WHERE c.id = p_contact_id;

  IF v_caller_role = 'referrer' THEN
    RAISE EXCEPTION 'Referrers can not use this feature';
  END IF;

  IF v_caller_division_id IS NOT NULL THEN
    v_division_out := v_caller_division_id;
  ELSIF v_owner_division_id IS NOT NULL THEN
    v_division_out := v_owner_division_id;
  END IF;

  IF v_division_out IS NULL THEN
    RAISE EXCEPTION 'Either you must be associated with a specific branch or the beneficiary must be assigned to a specific branch - as inactive, pending or active';
  END IF;

  INSERT INTO public.contacts_allotment
      (contact_id, division_id, date, time, visit_num, attended, serving, served, type) 
  VALUES
      (p_contact_id, v_division_out, p_date::date, now()::time, NULL, true, false, false, p_type)
      RETURNING id INTO v_id;
  INSERT INTO public.contacts_notes
      (contact_id, note, is_sensitive, is_pinned, created_by, updated_by)
  VALUES
      (p_contact_id, p_note, false, false, p_user_id, p_user_id);
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_allotment_attendance"("p_id" "uuid") RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY INVOKER
  SET "search_path" TO 'public'
  AS $$
DECLARE
  v_caller_role text;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark attendance';
    END IF;
  
    SELECT role::text
    INTO v_caller_role
    FROM public.user_profiles
    WHERE user_id = auth.uid();

    IF v_caller_role NOT IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate') THEN
      RAISE EXCEPTION 'Referrers can not administer food parcels';
    END IF;

    UPDATE public.contacts_allotment
       SET attended = TRUE,
        updated_at = now()
     WHERE id = p_id
       AND attended = FALSE;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_allotment_serving"("p_id" "uuid") RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY INVOKER
  SET "search_path" TO 'public'
  AS $$
DECLARE
  v_caller_role text;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark as serving';
    END IF;

    SELECT role::text
    INTO v_caller_role
    FROM public.user_profiles
    WHERE user_id = auth.uid();

    IF v_caller_role NOT IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate') THEN
      RAISE EXCEPTION 'Referrers can not administer food parcels';
    END IF;

    UPDATE public.contacts_allotment
       SET serving = NOT serving,
        updated_at = now()
     WHERE id = p_id;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public."mark_allotment_served"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  v_caller_role text;
  -- v_contact_id uuid;
  -- v_is_active boolean;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can mark as served';
  END IF;

  SELECT role::text
  INTO v_caller_role
  FROM public.user_profiles
  WHERE user_id = auth.uid();

  IF v_caller_role NOT IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate') THEN
    RAISE EXCEPTION 'Referrers can not administer food parcels';
  END IF;

  UPDATE public.contacts_allotment
     SET served = TRUE,
      updated_at = now()
   WHERE id = p_id
     AND served = FALSE;

  -- SELECT contact_id
  -- INTO v_contact_id
  -- FROM public.contacts_allotment
  -- WHERE id = p_id;

  -- SELECT EXISTS (
  --   SELECT 1
  --   FROM public.contacts_allotment ca
  --   WHERE ca.contact_id = v_contact_id
  --     AND ca.date > now()::date + interval '1 day'
  --     AND ca.served = FALSE
  -- )
  -- INTO v_is_active;
  -- IF NOT v_is_active THEN
  --   UPDATE public.contacts
  --      SET status = 'inactive'::beneficiary_enum
  --    WHERE id = v_contact_id
  --      AND status = 'active'::beneficiary_enum;
  -- END IF;
  RETURN FOUND;
END;
$$;


CREATE OR REPLACE FUNCTION public.handle_allotment_complete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  UPDATE public.contacts c
     SET status = 'inactive'::beneficiary_enum,
         delayed_days = 7,
         duration_request = NULL
   WHERE c.status = 'active'::beneficiary_enum
     AND NOT EXISTS (
        SELECT 1
          FROM public.contacts_allotment ca
         WHERE ca.contact_id = c.id
           AND ca.date >= (now() - INTERVAL '1 day')::date

     );
  RETURN NULL;
END;
$$;

--Allotment summary
CREATE OR REPLACE FUNCTION public."get_allotment_summary"(
  p_division_id  uuid,
  p_start_ts     timestamptz,
  p_end_ts       timestamptz
)
RETURNS TABLE (
  week_start      date,
  cases           bigint,
  dropins         bigint,
  referrals       bigint,
  absent          bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can call this function';
  END IF;

  RETURN QUERY
  SELECT
    (date_trunc('week', date)::date + INTERVAL '1 day')::date AS week_start,
    COUNT(*) AS cases,
    SUM(CASE WHEN type = 'drop_in' AND attended = true THEN 1 ELSE 0 END) AS dropins,
    SUM(CASE WHEN type = 'referral' AND attended = true THEN 1 ELSE 0 END) AS referrals,
    SUM(CASE WHEN type = 'referral' AND attended = false THEN 1 ELSE 0 END) AS absent
  FROM public.contacts_allotment
  WHERE division_id = p_division_id
    AND date >= p_start_ts::date
    AND date < p_end_ts::date
  GROUP BY week_start
  ORDER BY week_start;
END;
$$;

CREATE OR REPLACE FUNCTION public."get_allotment_by_caller_summary"(
  p_start_ts     timestamptz,
  p_end_ts       timestamptz
)
RETURNS TABLE (
  week_start      date,
  cases           bigint,
  referrals       bigint,
  absent          bigint,
  workforce       bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_caller_id uuid := auth.uid();
  v_entity_id uuid;
  v_workforce bigint := 1;
BEGIN
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can call this function';
  END IF;

  SELECT entity_id INTO v_entity_id FROM get_user_profile_info(auth.uid());

  SELECT COUNT(*)::bigint INTO v_workforce
  FROM public.user_profiles u
  JOIN LATERAL get_user_profile_info(u.id) up ON TRUE
  WHERE up.entity_id = v_entity_id
    AND up.role = 'referrer';

  RETURN QUERY
  SELECT
    (date_trunc('week', ca.date)::date + INTERVAL '1 day')::date AS week_start,
    COUNT(*) AS cases,
    SUM(CASE WHEN ca.type = 'referral' AND ca.attended = true THEN 1 ELSE 0 END) AS referrals,
    SUM(CASE WHEN ca.type = 'referral' AND ca.attended = false THEN 1 ELSE 0 END) AS absent,
    v_workforce AS workforce
  FROM public.contacts_allotment ca
  JOIN public.contacts_referrer cr ON ca.contact_id = cr.contact_id
  JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
  WHERE up.entity_id = v_entity_id
    AND up.role = 'referrer'
    AND ca.date >= p_start_ts::date
    AND ca.date < p_end_ts::date
  GROUP BY week_start
  ORDER BY week_start;
END;
$$;

CREATE OR REPLACE FUNCTION public."get_allotment_by_entity_summary"(
  p_start_ts     timestamptz,
  p_end_ts       timestamptz
)
RETURNS TABLE (
  week_start      date,
  cases           bigint,
  referrals       bigint,
  absent          bigint,
  workforce       bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_entity_id uuid;
  v_workforce bigint := 1;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can call this function';
  END IF;

  SELECT entity_id INTO v_entity_id FROM get_user_profile_info(auth.uid());

  SELECT COUNT(*)::bigint INTO v_workforce
  FROM public.user_profiles u
  JOIN LATERAL get_user_profile_info(u.id) up ON TRUE
  WHERE up.entity_id = v_entity_id
    AND up.role = 'referrer';

  RETURN QUERY
  SELECT
    (date_trunc('week', ca.date)::date + INTERVAL '1 day')::date AS week_start,
    COUNT(*) AS cases,
    SUM(CASE WHEN ca.type = 'referral' AND ca.attended = true THEN 1 ELSE 0 END) AS referrals,
    SUM(CASE WHEN ca.type = 'referral' AND ca.attended = false THEN 1 ELSE 0 END) AS absent,
    v_workforce AS workforce
  FROM public.contacts_allotment ca
  JOIN public.contacts_referrer cr ON ca.contact_id = cr.contact_id
  JOIN LATERAL get_user_profile_info(cr.referrer_id) up ON TRUE
  WHERE up.entity_id = v_entity_id
    AND up.role = 'referrer'
    AND ca.date >= p_start_ts::date
    AND ca.date < p_end_ts::date
  GROUP BY week_start
  ORDER BY week_start;
END;
$$;

-- Dashboard
CREATE OR REPLACE FUNCTION "public"."get_division_summary"(
  p_entity_id uuid DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  name text,
  pending_beneficiaries bigint,
  beneficiaries bigint,
  referrers bigint,
  workforce bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
   RAISE EXCEPTION 'Only authenticated users can view division summaries';
  END IF;
  RETURN QUERY
  SELECT
    d.id,
    d.name,
    p.cnt AS pending_beneficiaries,
    -- COALESCE(p.cnt,0) AS pending_beneficiaries,
    COALESCE(a.cnt,0) AS beneficiaries,
    COALESCE(r.cnt,0) AS referrers,
    COALESCE(w.cnt,0) AS workforce
  FROM public.divisions d

  LEFT JOIN LATERAL get_my_profile() up_u ON up_u.division_id = d.id

  LEFT JOIN LATERAL (
      SELECT *
      FROM get_my_profile() up_u
      WHERE up_u.division_id = d.id
  ) up_user ON true

  LEFT JOIN LATERAL (
      SELECT COUNT(*) AS cnt
      FROM public.contacts c
      WHERE  c.status = 'pending'
  ) p ON true

  LEFT JOIN LATERAL (
      SELECT COUNT(*) AS cnt
      FROM public.contacts c
      JOIN LATERAL get_user_profile_info(c.owner_id) up2 ON TRUE
      WHERE up2.division_id = d.id
        AND c.status = 'active'
  ) a ON true

  LEFT JOIN LATERAL (
      SELECT COUNT(*) AS cnt
      FROM public.user_profiles up2
      WHERE up2.division_id = d.id
        AND up2.role = 'referrer'
        AND up2.is_active = true
  ) r ON true

  LEFT JOIN LATERAL (
      SELECT COUNT(*) AS cnt
      FROM public.user_profiles up2
      WHERE up2.division_id = d.id
        AND up2.role IN ('manager','branch_manager','specialist','associate')
        AND up2.is_active = true
  ) w ON true

  WHERE (p_entity_id IS NOT NULL AND d.entity_id = p_entity_id)
     OR (p_entity_id IS NULL AND up_user IS NOT NULL)
     OR (up_user.role = 'referrer'); --@link referrers to all relevant entities
END;
$$;


CREATE OR REPLACE FUNCTION "public"."get_referrals_by_caller_summary"()
RETURNS TABLE (
  id uuid,
  name text,
  pending_beneficiaries bigint,
  beneficiaries bigint,
  workforce bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_role text;
  v_entity_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can view referral summaries';
  END IF;
  SELECT up_u.role, up_u.entity_id INTO v_role, v_entity_id
  FROM public.get_my_profile() up_u;
  IF v_role != 'referrer' THEN
    RAISE EXCEPTION 'Only referrers can view referral summaries';
  END IF;
  RETURN QUERY
  SELECT
    up.id,
    up.full_name,
    COALESCE(SUM(CASE WHEN c.status = 'pending' THEN 1 ELSE 0 END), 0)::bigint AS pending_beneficiaries,
    COALESCE(SUM(CASE WHEN c.status = 'active' THEN 1 ELSE 0 END), 0)::bigint AS beneficiaries,
    0::bigint AS workforce
  FROM public.user_profiles up
  LEFT JOIN public.contacts_referrer cr ON cr.referrer_id = up.user_id
  LEFT JOIN public.contacts c ON cr.contact_id = c.id
  WHERE up.entity_id = v_entity_id
    AND cr.created_at >= (now() - interval '12 months')
  GROUP BY up.user_id;
END;
$$;

-- Division management
--used in admin's role management and pending beneficiary assignment
CREATE OR REPLACE FUNCTION "public"."get_divisions_by_entity"(
  p_entity_id uuid DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  name text,
  head_id uuid,
  manager_id uuid,
  entity_id uuid,
  street_address text,
  postcode text,
  region_id uuid,
  is_active text,
  created_at timestamp with time zone
)
LANGUAGE sql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT
    d.id,
    d.name,
    d.head_id,
    d.manager_id,
    d.entity_id,
    d.street_address,
    d.postcode,
    d.region_id,
    d.is_active,
    d.created_at
  FROM public.divisions d
  WHERE (p_entity_id IS NULL OR d.entity_id = p_entity_id)
    --AND d.is_active = true
  ORDER BY d.name;
$$;

CREATE OR REPLACE FUNCTION public.create_division(
    p_name text,
    p_entity_id uuid,
    p_street_address text,
    p_postcode text,
    p_region_id uuid,
    p_head_id uuid DEFAULT NULL
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
DECLARE
    new_id uuid;
    new_row public.divisions; --for audit log
BEGIN
    IF p_head_id IS NULL THEN
        SELECT head_id
        INTO p_head_id
        FROM public.divisions d
        WHERE d.entity_id = p_entity_id
          AND d.head_id IS NOT NULL
          AND EXISTS (
              SELECT 1
              FROM public.user_profiles u
              WHERE u.user_id = d.head_id
          )
        ORDER BY d.created_at
        LIMIT 1;
    END IF;

    INSERT INTO public.divisions (name, entity_id, street_address, postcode, region_id, head_id, created_at, is_active)
    VALUES (p_name, p_entity_id, p_street_address, p_postcode, p_region_id, p_head_id, now(), true)
     RETURNING * INTO new_row;
     new_id := new_row.id;

  INSERT INTO public.division_settings (
    division_id,
    setting_key,
    setting_value
  )
  SELECT
    new_id,
    unnest(array['fee', 'allotment_weeks', 'exclusion_weeks', 'frequency'])::division_setting_enum,
    unnest(array['0', '6', '12', '0']) 
  ON CONFLICT DO NOTHING;

  INSERT INTO public.division_open (division_id, day_of_week, is_open, open_time, close_time)
   SELECT new_id, generate_series(0, 6), false, NULL, NULL; --'00:00'::time, '17:00'::time;

  PERFORM log_audit_event('CREATE', 'divisions', new_id, NULL, row_to_json(new_row)::jsonb);
  RETURN new_id;
END;
$$;
 
CREATE OR REPLACE FUNCTION public."update_division"(
  p_id          uuid,
  p_name        text,
  p_entity_id   uuid,
  p_street_address text,
  p_postcode    text,
  p_region_id   uuid,
  p_head_id     uuid DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
DECLARE
  v_head_id uuid;
  old_row jsonb; --for audit log
   new_row  public.divisions; --for audit log
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can update divisions';
  END IF;
  --@ add check on role to match policy
  SELECT row_to_json(d)
  INTO old_row
  FROM public.divisions d
  WHERE d.id = p_id;

  IF p_head_id IS NULL THEN
    SELECT head_id
      INTO v_head_id
      FROM public.divisions d
      WHERE d.entity_id = p_entity_id
        AND d.head_id IS NOT NULL
      ORDER BY d.created_at
      LIMIT 1;
  ELSE
    v_head_id := p_head_id;
  END IF;

  UPDATE public.divisions
  SET   name      = COALESCE(p_name, name),
        entity_id = COALESCE(p_entity_id, entity_id),
        street_address = COALESCE(p_street_address, street_address),
        postcode  = COALESCE(p_postcode, postcode),
        region_id = COALESCE(p_region_id, region_id),
        head_id   = COALESCE(v_head_id, head_id)
  WHERE id = p_id
  RETURNING * INTO new_row;
  PERFORM log_audit_event('UPDATE', 'divisions', p_id, old_row, row_to_json(new_row)::jsonb);
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public."delete_division"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
DECLARE
  old_row jsonb; --for audit_log
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can delete divisions';
  END IF;
  --@add check on role to match policy
  SELECT row_to_json(d)::jsonb
  INTO old_row
  FROM public.divisions d
  WHERE d.id = p_id;

  DELETE FROM public.divisions
  WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have the required privilages to complete this action';
  END IF;
  PERFORM log_audit_event('DELETE', 'divisions', p_id, old_row, NULL);
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."update_division_manager"()
RETURNS trigger
LANGUAGE "plpgsql"
SECURITY DEFINER
SET "search_path" TO 'public', 'auth'
AS $$
DECLARE
  other_manager uuid;
BEGIN
  -- IF auth.uid() IS NULL THEN --@ Restore when not using seed data
  --   RAISE EXCEPTION 'Only authenticated users can update division manager';
  -- END IF;
  --Manager added / moved to a division
  IF NEW.role = 'manager' AND NEW.is_active AND NEW.division_id IS NOT NULL THEN
    UPDATE public.divisions
       SET manager_id = NEW.user_id
     WHERE id = NEW.division_id;
    RETURN NEW;
  END IF;
  --Manager removed / deactivated / moved out of division
  IF OLD.role = 'manager' AND OLD.is_active AND OLD.division_id IS NOT NULL THEN
    IF TG_OP = 'DELETE' OR
       (NEW.role <> 'manager' OR NEW.is_active IS NOT TRUE OR NEW.division_id IS NULL) THEN
      SELECT id INTO other_manager
      FROM public.user_profiles
      WHERE division_id = OLD.division_id
        AND role = 'manager'
        AND is_active
        AND id <> OLD.id
      LIMIT 1;
      IF other_manager IS NULL THEN
        UPDATE public.divisions
           SET manager_id = NULL
         WHERE id = OLD.division_id;
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;


-- Division open and closed
CREATE OR REPLACE FUNCTION public."get_division_open"("p_division_id" "uuid")
RETURNS TABLE (id uuid, day_of_week integer, is_open boolean, open_time time, close_time time)
LANGUAGE sql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
  SELECT id, day_of_week, is_open, open_time, close_time
  FROM public.division_open
  WHERE division_id = p_division_id;
$$;

CREATE OR REPLACE FUNCTION "public"."create_contact_days"(
    p_contact_id uuid,
    p_days public.contacts_days[]
) RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  INSERT INTO public.contacts_days (contact_id, day_of_week, is_available)
    SELECT p_contact_id, day_of_week, is_available FROM unnest(p_days);
END;
$$;

CREATE OR REPLACE FUNCTION "public"."upsert_division_open"(
    p_division_id uuid,
    p_day_of_week numeric,
    p_is_open boolean,
    p_open_time time DEFAULT NULL,
    p_close_time time DEFAULT NULL
) RETURNS void
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
    v_open_count integer;
    v_current_freq text;
    v_new_freq text;
BEGIN
  INSERT INTO public.division_open (division_id, day_of_week, is_open, open_time, close_time)
  VALUES (p_division_id, p_day_of_week::integer, p_is_open, p_open_time, p_close_time)
  ON CONFLICT (division_id, day_of_week) DO UPDATE
  SET is_open = EXCLUDED.is_open, open_time = EXCLUDED.open_time, close_time = EXCLUDED.close_time;

  IF p_is_open = false THEN
      UPDATE public.contacts_days cd
      SET day_of_week = p_day_of_week::integer,
          is_available = false
      FROM public.contacts c
      JOIN public.divisions d ON d.manager_id = c.owner_id
      WHERE cd.contact_id = c.id
        AND d.id = p_division_id
        AND cd.day_of_week = p_day_of_week::integer
        AND cd.is_available = true
        AND c.updated_at + interval '1 minute' >= cd.updated_at;
  END IF;

  SELECT COUNT(*) INTO v_open_count
  FROM public.division_open
  WHERE division_id = p_division_id
    AND is_open = true;

  UPDATE public.divisions 
  SET is_active = (v_open_count > 0)
  WHERE id = p_division_id;

  IF v_open_count IS NOT NULL THEN
    SELECT setting_value INTO v_current_freq
    FROM public.division_settings
    WHERE division_id = p_division_id
      AND setting_key = 'frequency';

    IF v_current_freq IS NOT NULL AND v_current_freq::integer > v_open_count THEN
      v_new_freq := v_open_count::text;
      INSERT INTO public.division_settings (division_id, setting_key, setting_value)
      VALUES (p_division_id, 'frequency'::division_setting_enum, v_new_freq)
      ON CONFLICT (division_id, setting_key) DO UPDATE
      SET setting_value = EXCLUDED.setting_value;
    END IF;
  END IF;
END;
$$;


CREATE OR REPLACE FUNCTION public."get_division_closed"("p_division_id" "uuid")
RETURNS TABLE (id uuid, division_id uuid, date timestamptz)
LANGUAGE sql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
  SELECT id, division_id, date
  FROM public.division_closed
  WHERE division_id = p_division_id;
$$;

CREATE OR REPLACE FUNCTION "public"."create_division_closed"(
    p_division_id uuid,
    p_date timestamptz
) RETURNS uuid
LANGUAGE plpgsql SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
DECLARE
    new_id uuid;
BEGIN
    INSERT INTO public.division_closed (division_id, date)
    VALUES (p_division_id, p_date)
    RETURNING id INTO new_id;
    RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION public."update_division_closed"(
  p_id uuid,
  p_date timestamptz
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
BEGIN
  UPDATE public.division_closed
  SET    date = COALESCE(p_date, date)
  WHERE  id = p_id;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public."delete_division_closed"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  DELETE FROM public.division_closed
  WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have the required privilages to complete this action';
  END IF;
  RETURN FOUND;
END;
$$;

-- Calendar CRUD
CREATE OR REPLACE FUNCTION public."get_tasks"()
RETURNS TABLE (
  id uuid,
  entry_type text,
  beneficiary_id uuid,
  beneficiary_name text,
  pic_id uuid,
  pic_name text,
  scheduled_at timestamptz,
  status text,
  notes text,
  created_by uuid,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can view tasks';
  END IF;
  RETURN QUERY
    SELECT
      ta.id,
      ta.entry_type,
      ta.beneficiary_id,
      co_b.name      AS beneficiary_name,
      ta.pic_id,
      co_pic.name    AS pic_name,
      ta.scheduled_at,
      ta.status,
      ta.notes,
      ta.created_by,
      ta.created_at
    FROM public.calendar ta
    LEFT JOIN public.contacts co_b
      ON ta.beneficiary_id = co_b.id
    LEFT JOIN public.contacts co_pic
      ON ta.pic_id = co_pic.id
    WHERE ta.entry_type <> 'event'
    ORDER BY ta.scheduled_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_calendar(
    start_date timestamptz,
    end_date   timestamptz
)
RETURNS TABLE (
    id            uuid,
    entry_type    text,
    subject       text,
    location      text,
    notes         text,
    scheduled_at  timestamptz,
    status        text,
    created_by    uuid,
    created_at    timestamptz
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
    v_role         text;
    v_entity_id    uuid;
    v_division_id  uuid;
    v_user_id      uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can view events';
    END IF;
    SELECT role, entity_id, division_id, user_id
    INTO   v_role, v_entity_id, v_division_id, v_user_id
    FROM   public.user_profiles
    WHERE  user_id = auth.uid();

    RETURN QUERY
    SELECT
        c.id, c.entry_type, c.subject, c.location, c.notes,
        c.scheduled_at, c.status, c.created_by, c.created_at
    FROM   public.calendar c
    JOIN   public.user_profiles up_creator
           ON c.created_by = up_creator.user_id
    WHERE  c.scheduled_at BETWEEN start_date AND end_date
    AND    (
            /* admin sees all */
            v_role = 'admin'
            /* high‑level roles see own entity */
            OR (v_role IN ('head','manager','branch_manager')
                AND up_creator.entity_id = v_entity_id)
            /* specialist/associate see own division */
            OR (v_role IN ('specialist','associate')
                AND up_creator.division_id = v_division_id)
            /* default: only own records */
            OR (v_role NOT IN ('admin','head','manager','branch_manager',
                               'specialist','associate')
                AND up_creator.user_id = v_user_id)
          )
    ORDER BY c.scheduled_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.create_calendar(
    p_entry_type   text,
    p_subject     text,
    p_location    text,
    p_beneficiary_id uuid,
    p_pic_id      uuid,
    p_scheduled_at timestamptz,
    p_status      text,
    p_notes       text,
    p_created_by  uuid
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  new_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can add events';
    END IF;
    INSERT INTO public.calendar (
        entry_type, subject, location, beneficiary_id, pic_id,
        scheduled_at, status, notes,
        created_by, created_at, updated_at
    ) VALUES (
        p_entry_type, P_subject, p_location, p_beneficiary_id, p_pic_id,
        p_scheduled_at, p_status, p_notes,
        p_created_by, now(), now()
    )
    RETURNING id INTO new_id;
    RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.create_calendar_bulk(events jsonb)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
  rec jsonb;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can add events';
  END IF;
  FOR rec IN SELECT * FROM jsonb_array_elements(events)
  LOOP
    INSERT INTO public.calendar (
        entry_type, subject, location, beneficiary_id, pic_id,
        scheduled_at, status, notes,
        created_by, created_at, updated_at
    ) VALUES (
        rec->>'p_entry_type',
        rec->>'p_subject',
        rec->>'p_location',
        (rec->>'p_beneficiary_id')::uuid,
        (rec->>'p_pic_id')::uuid,
        (rec->>'p_scheduled_at')::timestamptz,
        rec->>'p_status',
        rec->>'p_notes',
        (rec->>'p_created_by')::uuid,
        now(),
        now()
    );
  END LOOP;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_calendar(
    p_id          uuid,
    p_entry_type   text,
    p_subject     text,
    p_location    text,
    p_beneficiary_id uuid,
    p_pic_id      uuid,
    p_scheduled_at timestamptz,
    p_status      text,
    p_notes       text
) RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update events and tasks';
    END IF;
    --@ add role and user_id=created_by restrictions
    UPDATE public.calendar SET
        entry_type     = p_entry_type,
        subject       = p_subject,
        location      = p_location,
        beneficiary_id = p_beneficiary_id,
        pic_id        = p_pic_id,
        scheduled_at  = p_scheduled_at,
        status        = p_status,
        notes         = p_notes,
        updated_at    = now()
    WHERE id = p_id;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_calendar_status(
    p_id          uuid,
    p_status      text
) RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can update events and tasks';
    END IF;
    UPDATE public.calendar SET
        status        = p_status,
        updated_at    = now()
    WHERE id = p_id;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_calendar(
    p_id uuid
) RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET "search_path" TO "public"
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can delete events and tasks';
    END IF;
    DELETE FROM public.calendar WHERE id = p_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'You do not have the required privilages to complete this action';
    END IF;
    RETURN FOUND;
END;
$$;

-- Calendar-notifications
--
--
--
CREATE OR REPLACE FUNCTION "public"."calendar_notify_insert"()
RETURNS trigger
LANGUAGE plpgsql
SET "search_path" TO "public"
AS $$
DECLARE
    v_role text := 'specialist';
    v_type text := 'calendar';
    v_link text := '/calendar';
    v_message text := 'A new calendar item has been added';
    v_entity_id uuid;
    v_dynamic_role text;
BEGIN
    SELECT u.entity_id INTO v_entity_id
    FROM public.user_profiles u
    WHERE u.user_id = NEW.created_by;

    CASE NEW.entry_type
        WHEN 'referrer_request' THEN
            SELECT setting_value INTO v_dynamic_role
            FROM public.entity_settings
            WHERE entity_id = v_entity_id
              AND setting_key = 'referrer_request';

            v_role := COALESCE(v_dynamic_role, 'branch_manager');
            v_type := 'task';
            v_link := '/tasks';
            v_message := 'You have a new referrer request';
        WHEN 'beneficiary_request' THEN
            v_role := 'specialist';
            v_type := 'task';
            v_link := '/tasks';
            v_message := 'You have a new beneficiary request';
        WHEN 'specialist_todo' THEN
            v_role := 'specialist';
            v_type := 'task';
            v_link := '/tasks';
            v_message := 'A todo item for specialist has been added';
        WHEN 'associate_todo' THEN
            v_role := 'associate';
            v_type := 'task';
            v_link := '/tasks';
            v_message := 'A todo item for associates has been added';
        WHEN 'event' THEN
            v_role := 'branch_manager';
            v_type := 'calendar';
            v_link := '/calendar';
            v_message := 'A new event has been added';
        ELSE
            NULL;
    END CASE;

    INSERT INTO public.notifications (
        org_role,
        type,
        title,
        message,
        link,
        meta,
        created_at,
        calendar_id
    ) VALUES (
        v_role,
        v_type::public.notification_type_enum,
        v_message,
        v_message,
        v_link,
        '{}'::jsonb,
        now(),
        NEW.id
    );
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."populate_notifications_user"()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
DECLARE
    v_creator_entity uuid;
    v_user_ids       uuid[];
    v_referrer_id    uuid;
    v_target_role    text;
BEGIN
    IF NEW.calendar_id IS NOT NULL THEN
        SELECT u.entity_id
          INTO v_creator_entity
          FROM public.calendar c
          JOIN public.user_profiles u
            ON c.created_by = u.user_id
         WHERE c.id = NEW.calendar_id;
    ELSE
        SELECT u.entity_id
          INTO v_creator_entity
          FROM public.user_profiles u
         WHERE u.user_id = auth.uid();
    END IF;

    IF NEW.type = 'dm' THEN
        v_user_ids := ARRAY[]::uuid[];

    ELSIF NEW.type = 'alert' THEN
        SELECT array_agg(user_id)
          INTO v_user_ids
          FROM public.user_profiles
         WHERE role = NEW.org_role::role_enum
           AND entity_id = v_creator_entity
           AND is_active;

    ELSIF NEW.type = 'task' THEN
        CASE NEW.org_role
            WHEN 'specialist', 'all_specialist' THEN
                SELECT array_agg(user_id)
                  INTO v_user_ids
                  FROM public.user_profiles
                 WHERE role IN ('branch_manager'::role_enum,'specialist'::role_enum)
                   AND entity_id = v_creator_entity
                   AND is_active;

            WHEN 'associate' THEN
                SELECT array_agg(user_id)
                  INTO v_user_ids
                  FROM public.user_profiles
                 WHERE role = 'associate'::role_enum
                   AND entity_id = v_creator_entity
                   AND is_active;

            WHEN 'branch_manager' THEN
                SELECT array_agg(user_id)
                  INTO v_user_ids
                  FROM public.user_profiles
                 WHERE role = 'branch_manager'::role_enum
                   AND entity_id = v_creator_entity
                   AND is_active;

            WHEN 'referrer' THEN
                SELECT array_agg(user_id)
                  INTO v_user_ids
                  FROM public.user_profiles
                 WHERE role = 'referrer'::role_enum
                   AND entity_id = v_creator_entity
                   AND is_active;

            ELSE
                v_user_ids := ARRAY[]::uuid[];
        END CASE;

    ELSIF NEW.type = 'calendar' THEN
        SELECT array_agg(user_id)
          INTO v_user_ids
          FROM public.user_profiles
         WHERE role = 'branch_manager'::role_enum
           AND entity_id = v_creator_entity
           AND is_active;

    ELSIF NEW.type IN ('ref_decision', 'referral') THEN
        SELECT cr.referrer_id INTO v_referrer_id
        FROM public.contacts_referrer cr
        JOIN public.notifications n ON n.contact_id = cr.contact_id
        WHERE n.id = NEW.id
        ORDER BY cr.created_at DESC
        LIMIT 1;

        IF NEW.type = 'ref_decision' AND v_referrer_id IS NOT NULL THEN
            v_user_ids := ARRAY[v_referrer_id];
        END IF;

        IF NEW.type = 'referral' AND v_referrer_id IS NOT NULL THEN
            SELECT array_agg(up.user_id) INTO v_user_ids
            FROM public.user_profiles up
            JOIN public.contacts c ON c.owner_id = up.user_id
            JOIN public.notifications n ON n.contact_id = c.id
            WHERE n.id = NEW.id
              AND up.entity_id = (SELECT entity_id FROM public.user_profiles WHERE user_id = c.owner_id)
              AND up.is_active
              AND up.role::text = NEW.org_role;
              --(
              --   CASE
              --       WHEN (SELECT division_id FROM public.user_profiles WHERE user_id = c.owner_id) IS NULL
              --       THEN 'head'
              --       ELSE (SELECT setting_value FROM public.entity_settings WHERE entity_id = (SELECT entity_id FROM public.user_profiles WHERE user_id = c.owner_id) AND setting_key = 'contact_notify')
              --   END
              -- );
        END IF;

    ELSE
        v_user_ids := ARRAY[]::uuid[];
    END IF;

    IF v_user_ids IS NOT NULL THEN
        INSERT INTO public.notifications_user(notification_id, user_id)
        SELECT NEW.id, uid
          FROM unnest(v_user_ids) AS uid;
    END IF;

    RETURN NEW;
END;
$$;
--
--
--



CREATE OR REPLACE FUNCTION "public"."get_user_notifications"(
  p_include_read boolean DEFAULT true
)
RETURNS TABLE(
  id uuid,
  org_role text,
  type public.notification_type_enum,
  title text,
  message text,
  link text,
  meta jsonb,
  is_read boolean,
  created_at timestamptz
)
LANGUAGE plpgsql 
SECURITY INVOKER
SET search_path TO 'public'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can view notifications';
    END IF;
  RETURN QUERY
  SELECT n.id,
         n.org_role,
         n.type,
         n.title,
         n.message,
         n.link,
         n.meta,
         nu.is_read,
         nu.created_at
  FROM notifications_user nu
  JOIN notifications n ON nu.notification_id = n.id
  LEFT JOIN user_settings us
    ON us.user_id = auth.uid()
   AND us.setting_key::text = CASE
        WHEN n.type = 'task'     THEN 'notification_tasks'
        WHEN n.type = 'calendar' THEN 'notification_calendar'
        ELSE NULL
      END
  WHERE nu.user_id = auth.uid()
    AND (p_include_read OR NOT nu.is_read)
    AND (us.setting_key IS NULL OR us.setting_value = 'true')
  ORDER BY nu.created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public."calendar_notify_delete"()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
BEGIN
    DELETE FROM public.notifications
    WHERE calendar_id = OLD.id;
    RETURN OLD;
END;
$$;

CREATE OR REPLACE FUNCTION public."create_notification"(
    p_title        text,
    p_message      text,
    p_link         text,
    p_type         public.notification_type_enum,
    p_target_user  uuid DEFAULT NULL,         
    p_org_role     text DEFAULT NULL,    
    p_calendar_id  uuid DEFAULT NULL     
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
    v_notif_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can add notifications';
    END IF;
    INSERT INTO public.notifications
        (calendar_id, org_role, type, title, message, link, meta)
    VALUES
        (p_calendar_id, p_org_role, p_type, p_title, p_message, p_link, '{}'::jsonb)
    RETURNING id INTO v_notif_id;
    
    IF p_type = 'dm' AND p_target_user IS NOT NULL THEN
        INSERT INTO public.notifications_user
            (notification_id, user_id)
        VALUES
            (v_notif_id, p_target_user);
      END IF;

    RETURN v_notif_id;
END;
$$;


-- Notification read and timed delete
CREATE OR REPLACE FUNCTION "public"."mark_notification_read"("p_id" "uuid") RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY DEFINER
  SET "search_path" TO 'public'
  AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark notifications as read';
    END IF;
    UPDATE public.notifications_user
       SET is_read = TRUE, read_at = NOW()
     WHERE notification_id = p_id
       AND user_id = auth.uid()
       AND is_read = FALSE;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_all_notifications_read"()
  RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY DEFINER
  SET "search_path" TO 'public'
  AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark notifications as read';
    END IF;
    UPDATE public.notifications_user
       SET is_read = TRUE, read_at = NOW()
     WHERE user_id = auth.uid()
       AND is_read = FALSE;
    RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."mark_notifications_read_by_type"(p_type public.notification_type_enum, p_org_role text DEFAULT NULL)
  RETURNS BOOLEAN
  LANGUAGE "plpgsql" SECURITY DEFINER
  SET "search_path" TO 'public'
  AS $$
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can mark notifications as read';
    END IF;
    UPDATE public.notifications_user
       SET is_read = TRUE, read_at = NOW()
     WHERE user_id = auth.uid()
       AND is_read = FALSE
       AND notification_id IN (
            SELECT id
              FROM public.notifications
             WHERE type = p_type
               AND (p_org_role IS NULL OR org_role = p_org_role)
       );
    RETURN FOUND;
END;
$$;


CREATE OR REPLACE FUNCTION public.delete_old_notifications() RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'public'
AS $$
BEGIN
  DELETE FROM public.notifications
  WHERE created_at < NOW() - INTERVAL '1 month';
  RETURN NULL;
END;
$$;

-- Organisation CRUD
CREATE OR REPLACE FUNCTION "public"."get_organisations"("p_region_id" "uuid")
RETURNS TABLE (
  id uuid,
  name text,
  org_type org_type_enum,
  service text,
  address jsonb,
  region_id uuid,
  website text,
  phone text,
  email text,
  approval_status text,
  is_active boolean,
  notes text,
  created_by uuid
)
LANGUAGE sql
SET "search_path" TO 'public'
SECURITY INVOKER
AS $$
  SELECT
    id, name, org_type, service, address, region_id, website, phone, email, approval_status, is_active, notes, created_by
  FROM organisations
  WHERE is_active = true AND approval_status = 'approved' 
  AND (
      p_region_id IS NULL
      OR region_id = p_region_id
    )
  ORDER BY name ASC;
$$;

CREATE OR REPLACE FUNCTION "public"."create_organisation"(
  p_name text,
  p_org_type org_type_enum,
  p_service text,
  p_address jsonb,
  p_region_id uuid,
  p_website text,
  p_phone text,
  p_email text,
  p_approval_status text,
  p_is_active boolean,
  p_notes text,
  p_created_by uuid
) RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public'
AS $$
DECLARE
    new_id uuid;
BEGIN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Only authenticated users can add services';
    END IF;
    INSERT INTO public.organisations (name, org_type, service, address, region_id, website, phone, email, approval_status, is_active, notes, created_by, created_at, updated_at)
    VALUES (p_name, p_org_type, p_service, COALESCE(p_address, '{}'::jsonb), p_region_id, p_website, p_phone, p_email, p_approval_status, p_is_active, p_notes, p_created_by, now(), now())
    RETURNING id INTO new_id;
    RETURN new_id;
END;
$$;

CREATE OR REPLACE FUNCTION "public"."delete_organisation"(p_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path TO 'public', 'auth'
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Only authenticated users can delete services';
  END IF;
  DELETE FROM public.organisations
  WHERE id = p_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'You do not have the required privilages to complete this action';
  END IF;
  RETURN FOUND;
END;
$$;

---
-- Triggers
--

-- Trigger: after insert on auth.users
-- CREATE OR REPLACE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- CREATE OR REPLACE TRIGGER "calendar_delete_trigger" BEFORE DELETE ON "public"."calendar" FOR EACH ROW EXECUTE FUNCTION "public"."calendar_delete_trigger"();

-- CREATE OR REPLACE TRIGGER "calendar_insert_trigger" BEFORE INSERT ON "public"."calendar" FOR EACH ROW EXECUTE FUNCTION "public"."calendar_insert_trigger"();

-- CREATE OR REPLACE TRIGGER "calendar_update_trigger" BEFORE UPDATE ON "public"."calendar" FOR EACH ROW EXECUTE FUNCTION "public"."calendar_update_trigger"();

CREATE OR REPLACE TRIGGER "preserve_non_admin_fields_trigger" BEFORE UPDATE ON "public"."user_profiles" FOR EACH ROW EXECUTE FUNCTION "public"."preserve_non_admin_fields"();

CREATE OR REPLACE TRIGGER "validate_user_profile_trigger" BEFORE INSERT OR UPDATE ON "public"."user_profiles" FOR EACH ROW EXECUTE FUNCTION "public"."validate_user_profile_assignment"();

CREATE TRIGGER "contact_status_insert_trigger"
AFTER INSERT ON "public"."contacts"
FOR EACH ROW
EXECUTE FUNCTION "public"."handle_contact_status"();

CREATE TRIGGER "contact_status_update_trigger"
AFTER UPDATE ON "public"."contacts"
FOR EACH ROW
WHEN (OLD.status IS DISTINCT FROM NEW.status)
EXECUTE FUNCTION "public"."handle_contact_status"();

CREATE TRIGGER allotment_complete_trigger --@ consider changing to a cron job. This is not ideal
AFTER INSERT OR UPDATE ON public.contacts_allotment
FOR EACH ROW
EXECUTE FUNCTION public.handle_allotment_complete();

-- CREATE TRIGGER "contacts_note_insert_trigger"
-- AFTER INSERT ON "public"."contacts"
-- FOR EACH ROW
-- EXECUTE FUNCTION "public"."handle_contact_note"();

-- CREATE TRIGGER "contacts_note_update_trigger"
-- AFTER UPDATE ON "public"."contacts"
-- FOR EACH ROW
-- WHEN (OLD.notes IS DISTINCT FROM NEW.notes)
-- EXECUTE FUNCTION "public"."handle_contact_note"();

CREATE OR REPLACE TRIGGER entityHead_update_trigger
AFTER INSERT OR UPDATE OF "role"
ON "public"."user_profiles"
FOR EACH ROW
EXECUTE FUNCTION "public"."update_entity_head"();

CREATE OR REPLACE TRIGGER divisionManager_update_trigger
AFTER INSERT OR UPDATE OF role, division_id, is_active
ON public.user_profiles
FOR EACH ROW
EXECUTE FUNCTION public.update_division_manager();

CREATE OR REPLACE TRIGGER divisionManager_delete_trigger
AFTER DELETE
ON public.user_profiles
FOR EACH ROW
EXECUTE FUNCTION public.update_division_manager();

CREATE TRIGGER calendar_notify_delete_trigger
AFTER DELETE ON public.calendar
FOR EACH ROW
EXECUTE FUNCTION public.calendar_notify_delete();

CREATE TRIGGER delete_old_notifications_trigger --@ consider changing to a cron job. This is not ideal
AFTER INSERT ON public.notifications
FOR EACH STATEMENT EXECUTE FUNCTION public.delete_old_notifications();

-- CREATE TRIGGER trg_delete_user_settings
-- AFTER DELETE ON public.user_profiles
-- FOR EACH ROW EXECUTE FUNCTION public.delete_user_settings();

CREATE TRIGGER populate_notifications_user_trigger
AFTER INSERT ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.populate_notifications_user();

CREATE TRIGGER calendar_notify_insert_trigger
AFTER INSERT ON public.calendar
FOR EACH ROW
EXECUTE FUNCTION public.calendar_notify_insert();


--
-- Policies and RLS
--


ALTER TABLE "public"."audit_logs" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "audit_logs_select" ON "public"."audit_logs" FOR SELECT USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum"]))))));

CREATE POLICY "audit_logs_insert" ON "public"."audit_logs" FOR INSERT TO "authenticated" WITH CHECK (("user_id" = (select auth.uid())));

CREATE POLICY "audit_logs_delete" ON "public"."audit_logs" FOR DELETE USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum"]))))));


ALTER TABLE "public"."contacts" ENABLE ROW LEVEL SECURITY;

CREATE POLICY contacts_select ON public.contacts
FOR SELECT TO authenticated
USING (
  owner_id = (select auth.uid())
  OR EXISTS (
    SELECT 1
    FROM public.user_profiles up
    WHERE up.user_id = (select auth.uid())
      AND (up.role::text = 'admin'
      OR (
       up.role::text IN ('head', 'manager', 'referrer')
      AND up.region_id = contacts.region_id  
      AND (up.is_active)
      ))
  )
  OR EXISTS (
    SELECT 1
    FROM public.user_profiles up
    JOIN public.user_profiles up_owner
      ON up_owner.user_id = contacts.owner_id
    WHERE up.user_id = (select auth.uid())
      AND (
        (up.role::text IN ('head', 'manager', 'referrer') AND up.region_id = up_owner.region_id AND (up.is_active))
        OR (up.role::text IN ('branch_manager','specialist') AND up.entity_id = up_owner.entity_id AND (up.is_active))
        OR (up.role::text = 'associate' AND up.entity_id = up_owner.entity_id AND up.division_id = up_owner.division_id AND (up.is_active))
      )
  )
  OR EXISTS (
    SELECT 1
    FROM public.contacts_referrer cr
    WHERE cr.contact_id = contacts.id
      AND cr.referrer_id = auth.uid()
  )
);

CREATE POLICY contacts_insert ON public.contacts
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.user_profiles up
      WHERE up.user_id = (select auth.uid())
        AND up.role::text IN ('admin', 'head', 'manager', 'referrer', 'branch_manager', 'specialist')
        AND (up.is_active)
    )
  );

CREATE POLICY contacts_update ON public.contacts
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate'))))));

CREATE POLICY contacts_delete ON public.contacts
  FOR DELETE TO authenticated
  USING (
    owner_id = (select auth.uid())
    OR (SELECT role FROM public.user_profiles WHERE user_id = auth.uid()) = 'admin'
    OR EXISTS (
      SELECT 1
      FROM public.user_profiles up
      JOIN public.user_profiles up_owner
        ON up_owner.user_id = contacts.owner_id
      WHERE up.user_id = (select auth.uid())
        AND (
          (up.role::text IN ('head', 'manager','branch_manager','specialist') AND up.entity_id = up_owner.entity_id AND (up.is_active))
          OR (up.role::text = 'associate' AND up.entity_id = up_owner.entity_id AND up.division_id = up_owner.division_id AND (up.is_active))
        )
    )
  );


ALTER TABLE "public"."contacts_referrer" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "contacts_referrer_select" ON "public"."contacts_referrer" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "contacts_referrer_insert" ON "public"."contacts_referrer" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM public.user_profiles up
  WHERE ((up.user_id = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate') ))))); --= ANY (ARRAY['admin'::"public"."role_enum", 'referrer'::"public"."role_enum", 'head'::"public"."role_enum", 'manager'::"public"."role_enum", 'branch_manager'::"public"."role_enum", 'specialist'::"public"."role_enum", 'associate'::"public"."role_enum"])

CREATE POLICY "contacts_referrer_update" ON "public"."contacts_referrer" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate'))))));

CREATE POLICY "contacts_referrer_delete" ON "public"."contacts_referrer" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = 'admin'::"public"."role_enum")))));


ALTER TABLE "public"."contacts_allotment" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "contacts_allotment_select" ON "public"."contacts_allotment" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "contacts_allotment_insert" ON "public"."contacts_allotment" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'referrer', 'manager', 'branch_manager', 'specialist') )))));

CREATE POLICY "contacts_allotment_update" ON "public"."contacts_allotment" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate'))))));

CREATE POLICY "contacts_allotment_delete" ON "public"."contacts_allotment" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text = 'admin')))));


ALTER TABLE "public"."contacts_notes" ENABLE ROW LEVEL SECURITY;

-- CREATE POLICY "contacts_notes_select" ON "public"."contacts_notes" 
-- FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "contacts_notes_select" ON "public"."contacts_notes"
FOR SELECT TO "authenticated"
USING (
  EXISTS (
    SELECT 1
    FROM public.contacts c
    WHERE c.id = contacts_notes.contact_id
      -- AND (
        -- c.owner_id = (select auth.uid())
        OR EXISTS (
          SELECT 1
          FROM public.user_profiles up
          WHERE up.user_id = (select auth.uid())
            AND (up.role::text = 'admin'
            OR (
             up.role::text IN ('head', 'manager')
            AND up.region_id = c.region_id
            AND (up.is_active)
            ))
        )
        OR EXISTS (
          SELECT 1
          FROM public.user_profiles up
          JOIN public.user_profiles up_owner
            ON up_owner.user_id = c.owner_id
          WHERE up.user_id = (select auth.uid())
            AND (
              (up.role::text IN ('head', 'manager') AND up.region_id = up_owner.region_id) AND (up.is_active)
              OR (up.role::text IN ('branch_manager','specialist') AND up.entity_id = up_owner.entity_id) AND (up.is_active)
              OR (up.role::text = 'associate' AND up.entity_id = up_owner.entity_id AND up.division_id = up_owner.division_id) AND (up.is_active)
            )
        )
        OR EXISTS (
          SELECT 1
          FROM public.contacts_referrer cr
          WHERE cr.contact_id = c.id
            AND cr.referrer_id = auth.uid()
        )
      -- )
  )
);

CREATE POLICY "contacts_notes_insert" ON "public"."contacts_notes" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate') )))));

CREATE POLICY "contacts_notes_update" ON "public"."contacts_notes" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'referrer', 'head', 'manager', 'branch_manager', 'specialist', 'associate'))))));

CREATE POLICY "contacts_notes_delete" ON "public"."contacts_notes" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text = 'admin')))));
  
ALTER TABLE "public"."referrer_rating" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "referrer_rating_select" ON "public"."referrer_rating" FOR SELECT TO "authenticated" USING (((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND (up.role::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'associate')))))));

CREATE POLICY "referrer_rating_insert" ON "public"."referrer_rating" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist') )))));

CREATE POLICY "referrer_rating_update" ON "public"."referrer_rating" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist'))))));


CREATE POLICY "referrer_rating_delete" ON "public"."referrer_rating" FOR DELETE TO "authenticated" USING (((SELECT "role" FROM "public"."get_my_profile"()) = 'admin'::"text"));

--Divisions
ALTER TABLE "public"."divisions" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "divisions_insert" ON "public"."divisions" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head'))))));

CREATE POLICY "divisions_select" ON "public"."divisions" FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "divisions_update" ON "public"."divisions" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head'))))));

CREATE POLICY "divisions_delete" ON "public"."divisions" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head'))))));

ALTER TABLE "public"."entities" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "entities_select" ON "public"."entities" FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "entities_insert" ON "public"."entities" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = 'admin'::"public"."role_enum")))));

CREATE POLICY "entities_update" ON "public"."entities" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = 'admin'::"public"."role_enum"))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = 'admin'::"public"."role_enum")))));

CREATE POLICY "entities_delete" ON "public"."entities" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = 'admin'::"public"."role_enum")))));

ALTER TABLE "public"."notifications" ENABLE ROW LEVEL SECURITY;

-- CREATE POLICY "notifications_select" ON public.notifications
-- FOR SELECT TO authenticated
-- USING (
--    EXISTS (
--      SELECT 1
--      FROM public.user_profiles up
--      WHERE up.user_id = auth.uid()
--        AND up.role = 'admin'
--    )
--    OR
--    EXISTS (
--      SELECT 1
--      FROM public.notifications_user nu
--      WHERE nu.notification_id = id
--        AND nu.user_id = auth.uid()
--    )
-- );

CREATE POLICY "notifications_select" ON public.notifications
FOR SELECT TO authenticated
USING (TRUE);

CREATE POLICY "notifications_insert" ON public.notifications
FOR INSERT TO authenticated
WITH CHECK (true);

CREATE POLICY "notifications_update" ON public.notifications
FOR UPDATE TO authenticated
USING (false); --restricted - no one can update

CREATE POLICY "notifications_delete" ON public.notifications
FOR DELETE TO authenticated
USING (false); --restricted - only automatic deletes after time period

-- CREATE POLICY "notifications_insert" ON public.notifications
-- FOR INSERT TO authenticated
-- WITH CHECK (
--   (user_id = auth.uid() AND type = 'dm')
--   OR (org_role IS NOT NULL AND type = 'alert')
-- );

-- CREATE POLICY "notifications_update" ON public.notifications
-- FOR UPDATE TO authenticated
-- USING (
--   (user_id = auth.uid() AND type = 'dm')
--   OR (org_role IS NOT NULL AND type = 'alert')
-- )
-- WITH CHECK (
--   (user_id = auth.uid() AND type = 'dm')
--   OR (org_role IS NOT NULL AND type = 'alert')
-- );

ALTER TABLE "public"."notifications_user" ENABLE ROW LEVEL SECURITY;

CREATE POLICY notifications_user_select ON public.notifications_user
FOR SELECT TO authenticated
USING (user_id = (select auth.uid()));

CREATE POLICY notifications_user_insert ON public.notifications_user
FOR INSERT TO authenticated
WITH CHECK (true); --@permissive to all authenticated

CREATE POLICY notifications_user_update ON public.notifications_user
FOR UPDATE TO authenticated
USING (false);


ALTER TABLE "public"."organisations" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "organisations_select" ON "public"."organisations" FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "organisations_insert" ON "public"."organisations" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum", 'manager'::"public"."role_enum", 'referrer'::"public"."role_enum", 'branch_manager'::"public"."role_enum", 'specialist'::"public"."role_enum", 'associate'::"public"."role_enum"]))))));

CREATE POLICY "organisations_update" ON "public"."organisations" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum", 'manager'::"public"."role_enum", 'referrer'::"public"."role_enum", 'branch_manager'::"public"."role_enum", 'specialist'::"public"."role_enum", 'associate'::"public"."role_enum"])))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum", 'manager'::"public"."role_enum", 'referrer'::"public"."role_enum", 'branch_manager'::"public"."role_enum", 'specialist'::"public"."role_enum", 'associate'::"public"."role_enum"]))))));

CREATE POLICY "organisations_delete" ON "public"."organisations" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role" = ANY (ARRAY['admin'::"public"."role_enum", 'head'::"public"."role_enum", 'manager'::"public"."role_enum", 'referrer'::"public"."role_enum", 'branch_manager'::"public"."role_enum", 'specialist'::"public"."role_enum"]))))));

ALTER TABLE "public"."calendar" ENABLE ROW LEVEL SECURITY;

CREATE POLICY calendar_select ON public.calendar FOR SELECT TO authenticated USING ( EXISTS (
      SELECT 1
      FROM public.user_profiles up
      WHERE up.user_id = (select auth.uid())
        AND up.role = ANY(
          ARRAY['admin','head','manager','branch_manager','specialist', 'associate', 'referrer']::public.role_enum[]
        )
        AND (up.is_active)
    )
  );

CREATE POLICY calendar_insert ON public.calendar FOR INSERT TO authenticated WITH CHECK (EXISTS (
      SELECT 1
      FROM public.user_profiles up_user
      LEFT JOIN public.user_profiles up_creator 
        ON up_creator.user_id = calendar.created_by
      WHERE up_user.user_id = auth.uid()
      AND (
        up_user.role IN ('admin', 'head')
        AND (up_user.is_active)
        OR (
          up_user.role IN ('manager', 'branch_manager', 'specialist', 'referrer')
          AND (up_user.entity_id = up_creator.entity_id OR up_creator.entity_id IS NULL)
          AND (up_user.is_active)
        )
      )
    ));

CREATE POLICY calendar_update ON public.calendar FOR UPDATE TO authenticated USING ( EXISTS (
      SELECT 1
      FROM public.user_profiles up_user
      LEFT JOIN public.user_profiles up_creator 
        ON up_creator.user_id = calendar.created_by
      WHERE up_user.user_id = auth.uid()
      AND (
        up_user.role IN ('admin', 'head')
        AND (up_user.is_active)
        OR (
          up_user.role IN ('manager', 'branch_manager', 'specialist')
          AND (up_user.entity_id = up_creator.entity_id OR up_creator.entity_id IS NULL)
          AND (up_user.is_active)
        )
        OR calendar.created_by = (select auth.uid())
      )
    )
  )
  WITH CHECK ( EXISTS (
      SELECT 1
      FROM public.user_profiles up_user
      LEFT JOIN public.user_profiles up_creator 
        ON up_creator.user_id = calendar.created_by
      WHERE up_user.user_id = auth.uid()
      AND (
        up_user.role IN ('admin', 'head')
        AND (up_user.is_active)
        OR (
          up_user.role IN ('manager', 'branch_manager', 'specialist')
          AND (up_user.entity_id = up_creator.entity_id OR up_creator.entity_id IS NULL)
          AND (up_user.is_active)
        )
        OR calendar.created_by = (select auth.uid())
      )
    )
  );

CREATE POLICY calendar_delete ON public.calendar FOR DELETE TO authenticated USING ( EXISTS (
      SELECT 1
      FROM public.user_profiles up_user
      LEFT JOIN public.user_profiles up_creator 
        ON up_creator.user_id = calendar.created_by
      WHERE up_user.user_id = auth.uid()
      AND (
        -- Admin & Head: Can delete anything
        up_user.role IN ('admin', 'head')
        AND (up_user.is_active)
        OR (
          up_user.role IN ('manager', 'branch_manager', 'specialist')
          AND (up_user.is_active)
          AND (up_user.entity_id = up_creator.entity_id OR up_creator.entity_id IS NULL)
        )
        OR calendar.created_by = (select auth.uid())
      )
    )
  );


ALTER TABLE "public"."system_settings" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "system_settings_select" ON "public"."system_settings" FOR SELECT TO "authenticated" USING (true);

ALTER TABLE "public"."user_settings" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "user_settings_select" ON "public"."user_settings" FOR SELECT USING (((select auth.uid()) = "user_id"));

CREATE POLICY "user_settings_update" ON "public"."user_settings" FOR UPDATE USING (((select auth.uid()) = "user_id"));

CREATE POLICY "user_settings_insert" ON "public"."user_settings" FOR INSERT WITH CHECK (("user_id" = (select auth.uid())));

-- CREATE POLICY "user_settings_delete" ON "public"."user_settings" USING (("public"."get_my_role"() = 'admin'::"text"));
--@

ALTER TABLE "public"."entity_settings" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "entity_settings_select" ON "public"."entity_settings" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "entity_settings_insert" ON "public"."entity_settings" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager') )))));

CREATE POLICY "entity_settings_update" ON "public"."entity_settings" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager'))))));

CREATE POLICY "entity_settings_delete" ON "public"."entity_settings" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND ("up"."role"::text = 'admin')))));

ALTER TABLE "public"."division_settings" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "division_settings_select" ON "public"."division_settings" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "division_settings_insert" ON "public"."division_settings" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager') )))));

CREATE POLICY "division_settings_update" ON "public"."division_settings" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager'))))));

CREATE POLICY "division_settings_delete" ON "public"."division_settings" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text = 'admin')))));

ALTER TABLE "public"."division_open" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "division_open_select" ON "public"."division_open" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "division_open_insert" ON "public"."division_open" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager') )))));

CREATE POLICY "division_open_update" ON "public"."division_open" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager'))))));
  
ALTER TABLE "public"."division_closed" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "division_closed_select" ON "public"."division_closed" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "division_closed_insert" ON "public"."division_closed" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager') )))));

CREATE POLICY "division_closed_update" ON "public"."division_closed" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager'))))));
  
CREATE POLICY "division_closed_delete" ON "public"."division_closed" 
FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager'))))));

ALTER TABLE "public"."contacts_days" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "contacts_days_select" ON "public"."contacts_days" 
FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "contacts_days_insert" ON "public"."contacts_days" 
FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'referrer') )))));

CREATE POLICY "contacts_days_update" ON "public"."contacts_days" 
FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'referrer')))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."user_profiles" "up"
  WHERE (("up"."user_id" = (select auth.uid())) AND (up.is_active) AND ("up"."role"::text IN ('admin', 'head', 'manager', 'branch_manager', 'specialist', 'referrer'))))));
  
CREATE POLICY "contacts_days_delete" ON "public"."contacts_days" 
FOR DELETE TO "authenticated" USING (true);

ALTER TABLE "public"."countries" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "countries_select" ON "public"."countries" FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "countries_update" ON "public"."countries" FOR UPDATE TO "authenticated" USING (( (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role")
  WHERE ("me"."role" = 'admin'::"text"))))) WITH CHECK (( (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role")
  WHERE ("me"."role" = 'admin'::"text")))));

CREATE POLICY "countries_delete" ON "public"."countries" FOR DELETE TO "authenticated" USING (((SELECT "role" FROM "public"."get_my_profile"()) = 'admin'::"text"));


ALTER TABLE "public"."regions" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "regions_select" ON "public"."regions" FOR SELECT TO "authenticated" USING (true);

CREATE POLICY "regions_update" ON "public"."regions" FOR UPDATE TO "authenticated" USING (( (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role")
  WHERE (("me"."role" = 'admin'::"text") OR (("me"."role" = 'head'::"text"))))))) WITH CHECK (( (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role")
  WHERE (("me"."role" = 'admin'::"text") OR (("me"."role" = 'head'::"text")))))));

CREATE POLICY "regions_delete" ON "public"."regions" FOR DELETE TO "authenticated" USING (((SELECT "role" FROM "public"."get_my_profile"()) = 'admin'::"text"));

-- Holding tables
ALTER TABLE "public"."holding_user" ENABLE ROW LEVEL SECURITY;
CREATE POLICY "holding_user_insert_anon" ON "public"."holding_user" FOR INSERT TO anon WITH CHECK (true);

CREATE POLICY "holding_user_select" ON "public"."holding_user" FOR SELECT TO "authenticated" USING (
  EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.user_id = (select auth.uid()) AND up.role::text IN ('admin', 'head'))
);

CREATE POLICY "holding_user_insert" ON "public"."holding_user" FOR INSERT TO "authenticated" WITH CHECK (true);

CREATE POLICY "holding_user_delete" ON "public"."holding_user" FOR DELETE TO "authenticated" USING (
  EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.user_id = (select auth.uid()) AND up.role::text IN ('admin', 'head'))
);

ALTER TABLE "public"."holding_entity" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "holding_entity_insert_anon" ON "public"."holding_entity" FOR INSERT TO anon WITH CHECK (true);

CREATE POLICY "holding_entity_select" ON "public"."holding_entity" FOR SELECT TO "authenticated" USING (
  EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.user_id = (select auth.uid()) AND up.role::text IN ('admin', 'head'))
);

CREATE POLICY "holding_entity_insert" ON "public"."holding_entity" FOR INSERT TO "authenticated" WITH CHECK (true);

CREATE POLICY "holding_entity_delete" ON "public"."holding_entity" FOR DELETE TO "authenticated" USING (
  EXISTS (SELECT 1 FROM public.user_profiles up WHERE up.user_id = (select auth.uid()) AND up.role::text = 'admin')
);

ALTER TABLE "public"."user_profiles" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "user_profiles_select" ON "public"."user_profiles" FOR SELECT TO "authenticated" USING ((("user_id" = (select auth.uid())) OR (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role", "entity_id", "division_id", "is_active")
  WHERE (("me"."role" = 'admin'::"text") OR (("me"."role" = 'head'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id")) OR (("me"."role" = ANY (ARRAY['manager'::"text", 'branch_manager'::"text", 'specialist'::"text", 'associate'::"text"])) AND ("me"."entity_id" = "user_profiles"."entity_id") AND ("me"."division_id" = "user_profiles"."division_id")))))));

CREATE POLICY "user_profiles_update" ON "public"."user_profiles" FOR UPDATE TO "authenticated" USING ((("user_id" = (select auth.uid())) OR (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role", "entity_id", "division_id", "is_active")
  WHERE (("me"."role" = 'admin'::"text") OR (("me"."role" = 'head'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id") AND (auth.uid() <> "user_profiles"."user_id")) OR (("me"."role" = 'manager'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id")) OR (("me"."role" = 'branch_manager'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id") AND ("me"."division_id" = "user_profiles"."division_id"))))))) WITH CHECK ((("user_id" = (select auth.uid())) OR (EXISTS ( SELECT 1
   FROM "public"."get_my_profile"() "me"("role", "entity_id", "division_id", "is_active")
  WHERE (("me"."role" = 'admin'::"text") OR (("me"."role" = 'head'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id") AND (auth.uid() <> "user_profiles"."user_id")) OR (("me"."role" = 'manager'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id")) OR (("me"."role" = 'branch_manager'::"text") AND (me.is_active) AND ("me"."entity_id" = "user_profiles"."entity_id") AND ("me"."division_id" = "user_profiles"."division_id")))))));

CREATE POLICY "user_profiles_delete" ON "public"."user_profiles" FOR DELETE TO "authenticated" USING (((SELECT "role" FROM "public"."get_my_profile"()) = 'admin'::"text"));

--
--Grants 
--

REVOKE EXECUTE ON FUNCTION "public"."log_audit_event"("p_action" "text", "p_table_name" "text", "p_record_id" "uuid", "p_old_values" "jsonb", "p_new_values" "jsonb") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_audit_logs"("p_filters" "jsonb", "p_page" "numeric", "p_page_size" "numeric") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_clear_audit_logs"("p_filters" "jsonb") FROM PUBLIC;

-- REVOKE EXECUTE ON FUNCTION "public"."ensure_admin_profile"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."user_update_profile"("p_user_id" "uuid", "p_full_name" "text", "p_phone" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."user_get_profile"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_my_profile"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_user_profile_info"("p_user_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_users_with_profiles"("p_query" "text", "p_role" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."update_user_password"("p_old_password" "varchar", "p_new_password" "varchar") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_manager_by_division"("p_division_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_system_settings"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."upsert_system_setting"("p_setting_key" "text", "p_setting_value" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_entity_settings"("p_entity_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."upsert_entity_setting"("p_entity_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_division_settings"("p_division_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."upsert_division_setting"("p_division_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_user_settings"("p_user_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."upsert_user_setting"("p_user_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."validate_user_profile_assignment"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_create_entity"("p_country_id" "uuid", "p_name" "text", "p_code" "text", "p_referrer" boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_delete_entity"("p_entity_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_delete_user"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_update_entity"("p_entity_id" "uuid", "p_name" "text", "p_code" "text", "p_is_active" boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_division"("p_name" "text", "p_entity_id" "uuid", "street_address" "text", "postcode" "text", "p_region_id" "uuid", "p_head_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."update_division"("p_id" "uuid", "p_name" "text", "p_entity_id" "uuid", "street_address" "text", "postcode" "text", "p_region_id" "uuid", "p_head_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."delete_division"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_country"(p_name text, p_code text, p_currency text) FROM PUBLIC;

-- REVOKE EXECUTE ON FUNCTION "public"."get_countries"() FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."update_country"(p_id uuid, p_name text, p_code text, p_currency text, p_is_active boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_region"(p_name text, p_code text, p_country_id uuid) FROM PUBLIC;

-- REVOKE EXECUTE ON FUNCTION "public"."get_regions"() FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."update_region"(p_id uuid, p_country_id uuid, p_name text, p_code text, p_is_active boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."admin_update_user_profile"("p_profile_id" "uuid", "p_role" "public"."role_enum", "p_is_active" boolean,
"p_entity_id" "uuid", "p_division_id" "uuid", "p_manager_id" "uuid", "p_region_id" "uuid") FROM PUBLIC;


REVOKE EXECUTE ON FUNCTION "public"."create_contact"("p_name" "text", "p_email" "text", "p_gender" public.gender_enum, "p_age_bracket" public.age_enum, "p_phone" "text", "p_address" "text", 
"p_postcode" "text", "p_region_id" "uuid", "p_adults_count"  "numeric", "p_children_gt16" "numeric", "p_children_lt16" "numeric", 
"p_notes" "text", "p_sensitive" boolean, "p_pinned" boolean, "p_status" "public"."beneficiary_enum", "p_delayed_days" numeric,
"p_duration_request" integer, "p_user_id" "uuid", 
"p_owner_id" "uuid", "p_days" integer[]) FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."update_contact"("p_id" "uuid", "p_name" "text", "p_email" "text", "p_gender" public.gender_enum, "p_age_bracket" public.age_enum, "p_phone" "text", 
"p_address" "text", "p_postcode" "text", "p_region_id" "uuid", "p_adults" "numeric", "p_children_gt16" "numeric", "p_children_lt16" "numeric", "p_infant" boolean, 
"p_allergies" boolean, "p_vegetarian" boolean, "p_hallal" boolean, "p_status" "public"."beneficiary_enum", "p_delayed_days" numeric, 
"p_duration_request" integer, "p_user_id" "uuid", "p_owner_id" "uuid","p_notes" "text" , "p_sensitive" boolean, "p_pinned" boolean) 
FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."delete_contact"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_allotment"("p_contact_id" "uuid") FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."insert_allotment_discretionary"("p_contact_id" "uuid", "p_user_id" "uuid", 
"p_date" "timestamptz", "p_type" "public"."allotment_type_enum", "p_note" "text") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."mark_allotment_attendance"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."mark_allotment_serving"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."mark_allotment_served"("p_id" "uuid") FROM PUBLIC; 

REVOKE EXECUTE ON FUNCTION "public"."get_allotment_summary"(uuid, timestamptz, timestamptz) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_allotment_by_caller_summary"(timestamptz, timestamptz) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_allotment_by_entity_summary"(timestamptz, timestamptz) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_division_summary"("p_entity_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_referrals_by_caller_summary"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_referrer_rating_ave"(p_caller_region_id uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_referrer_ratings"(p_referrer_id uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_referrer_rating"(p_referrer_id uuid, p_contact_id uuid, p_rate_screening numeric, 
  p_rate_support numeric, p_rate_inform numeric, p_rate_enumeration numeric, p_note text, p_created_by uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."update_referrer_rating"(p_id uuid, p_referrer_id uuid, p_contact_id uuid, p_rate_screening numeric, 
  p_rate_support numeric, p_rate_inform numeric, p_rate_enumeration numeric, p_note text, p_updated_by uuid) FROM PUBLIC;  

REVOKE EXECUTE ON FUNCTION "public"."delete_referrer_rating"(p_id uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_calendar"(text, text, text, uuid, uuid, timestamptz, text, text, uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."update_calendar"(uuid, text, text, text, uuid, uuid, timestamptz, text, text) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."update_calendar_status"(uuid, text) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."delete_calendar"("uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."mark_all_notifications_read"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."mark_notification_read"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."delete_old_notifications"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."preserve_non_admin_fields"() FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_contacts"(p_order_desc boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_contact_days"("p_contact_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."create_contact_days"("p_contact_id" "uuid", "p_days" public.contacts_days[]) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."upsert_contact_days"("p_contact_id" "uuid", "p_day_of_week" numeric, "p_available" boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."delete_contact_days"("p_contact_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."delete_contact_days"("p_id" "uuid") FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "public"."get_contact_notes"(p_contact_id uuid) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "mark_note_sensitive"("p_id" "uuid", "p_v" boolean) FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION "mark_note_pinned"("p_id" "uuid", "p_v" boolean) FROM PUBLIC;



GRANT EXECUTE ON FUNCTION "public"."log_audit_event"("p_action" "text", "p_table_name" "text", "p_record_id" "uuid", "p_old_values" "jsonb", "p_new_values" "jsonb") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_audit_logs"("p_filters" "jsonb", "p_page" "numeric", "p_page_size" "numeric") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_clear_audit_logs"("p_filters" "jsonb") TO authenticated;

-- GRANT EXECUTE ON FUNCTION "public"."ensure_admin_profile"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."user_get_profile"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_user_profile_info"("p_user_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."user_update_profile"("p_user_id" "uuid", "p_full_name" "text", "p_phone" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_my_profile"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_users_with_profiles"("p_query" "text", "p_role" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."update_user_password"("p_old_password" "varchar", "p_new_password" "varchar") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_manager_by_division"("p_division_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_system_settings"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."upsert_system_setting"("p_setting_key" "text", "p_setting_value" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_entities"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_entity_settings"("p_entity_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."upsert_entity_setting"("p_entity_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_division_settings"("p_division_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."upsert_division_setting"("p_division_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_user_settings"("p_user_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."upsert_user_setting"("p_user_id" "uuid", "p_setting_key" "text", "p_setting_value" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_create_entity"("p_country_id" "uuid","p_name" "text", "p_code" "text", "p_referrer" boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_entity"("p_entity_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_user"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_update_entity"("p_entity_id" "uuid", "p_name" "text", "p_code" "text", "p_is_active" boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."create_division"("p_name" "text", "p_entity_id" "uuid", "street_address" "text", "postcode" "text", "p_region_id" "uuid", "p_head_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."update_division"("p_id" "uuid", "p_name" "text", "p_entity_id" "uuid", "street_address" "text", "postcode" "text", "p_region_id" "uuid", "p_head_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."delete_division"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_division_open"("p_division_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."upsert_division_open"("p_division_id" "uuid", "p_day_of_week" "numeric", "p_is_open" boolean, "p_open_time" "time", "p_close_time" "time") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_division_closed"("p_division_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."create_division_closed"("p_division_id" "uuid", "p_date" "timestamptz") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."update_division_closed"("p_id" "uuid", "p_date" "timestamptz") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."delete_division_closed"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."create_country"(p_name text, p_code text, p_currency text) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_countries"() TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."update_country"(p_id uuid, p_name text, p_code text, p_currency text, p_is_active boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."create_region"(p_name text, p_code text, p_country_id uuid) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."update_region"(p_id uuid, p_country_id uuid, p_name text, p_code text, p_is_active boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."admin_update_user_profile"("p_profile_id" "uuid", "p_role" "public"."role_enum", "p_is_active" boolean, "p_entity_id" "uuid", "p_division_id" "uuid", "p_manager_id" "uuid", "p_region_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_regions"() TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."create_contact"("p_name" "text", "p_email" "text", "p_gender" public.gender_enum, 
  "p_age_bracket" public.age_enum, "p_phone" "text", "p_address" "text", "p_postcode" "text", "p_region_id" "uuid", 
  "p_adults_count"  "numeric", "p_children_gt16" "numeric", "p_children_lt16" "numeric", "p_notes" "text", "p_sensitive" boolean, "p_pinned" boolean,
  "p_status" "public"."beneficiary_enum", "p_delayed_days" numeric, "p_duration_request" integer, 
  "p_user_id" "uuid", "p_owner_id" "uuid", "p_days" integer[]) TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."update_contact"("p_id" "uuid", "p_name" "text", "p_email" "text", 
  "p_gender" public.gender_enum, "p_age_bracket" public.age_enum, "p_phone" "text", 
  "p_address" "text", "p_postcode" "text", "p_region_id" "uuid", "p_adults" "numeric", 
  "p_children_gt16" "numeric", "p_children_lt16" "numeric", "p_infant" boolean, 
  "p_allergies" boolean, "p_vegetarian" boolean, "p_hallal" boolean, "p_status" "public"."beneficiary_enum", 
  "p_delayed_days" numeric, "p_duration_request" integer, "p_user_id" "uuid", "p_owner_id" "uuid",
  "p_notes" "text", "p_sensitive" boolean, "p_pinned" boolean) 
  TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."delete_contact"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_allotment"("p_contact_id" "uuid") TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."insert_allotment_discretionary"("p_contact_id" "uuid", "p_user_id" "uuid", "p_date" "timestamptz", "p_type" "public"."allotment_type_enum", "p_note" "text") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."mark_allotment_attendance"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."mark_allotment_serving"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."mark_allotment_served"("p_id" "uuid") TO "authenticated"; 

GRANT EXECUTE ON FUNCTION "public"."get_allotment_summary"(uuid, timestamptz, timestamptz) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_allotment_by_caller_summary"(timestamptz, timestamptz) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_allotment_by_entity_summary"(timestamptz, timestamptz) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_division_summary"("p_entity_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_referrals_by_caller_summary"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_referrer_rating_ave"(p_referrer_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."get_referrer_ratings"(p_referrer_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."create_referrer_rating"(p_referrer_id uuid, p_contact_id uuid, p_rate_screening numeric, 
  p_rate_support numeric, p_rate_inform numeric, p_rate_enumeration numeric, p_note text, p_created_by uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."update_referrer_rating"(p_id uuid, p_referrer_id uuid, p_contact_id uuid, p_rate_screening numeric, 
  p_rate_support numeric, p_rate_inform numeric, p_rate_enumeration numeric, p_note text, p_updated_by uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."delete_referrer_rating"(p_id uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."create_calendar"(text, text, text, uuid, uuid, timestamptz, text, text, uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."update_calendar"(uuid, text, text, text, uuid, uuid, timestamptz, text, text) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."update_calendar_status"(uuid, text) TO authenticated;

GRANT EXECUTE ON FUNCTION "public"."delete_calendar"("uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."mark_all_notifications_read"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."mark_notification_read"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."delete_old_notifications"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."preserve_non_admin_fields"() TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_contacts"(p_order_desc boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_contact_days"("p_contact_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."create_contact_days"("p_contact_id" "uuid", "p_days" public.contacts_days[]) TO Authenticated;

GRANT EXECUTE ON FUNCTION "public"."upsert_contact_days"("p_contact_id" "uuid", "p_day_of_week" numeric, "p_available" boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."delete_contact_days"("p_contact_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."delete_contact_days"("p_id" "uuid") TO "authenticated";

GRANT EXECUTE ON FUNCTION "public"."get_contact_notes"(p_contact_id uuid) TO "authenticated";

GRANT EXECUTE ON FUNCTION "mark_note_sensitive"("p_id" "uuid", "p_v" boolean) TO "authenticated";

GRANT EXECUTE ON FUNCTION "mark_note_pinned"("p_id" "uuid", "p_v" boolean) TO "authenticated";

-- GRANT EXECUTE ON FUNCTION public.perform_status_notifications( --Internal CTEs. Grants not needed?
--     p_contact_id uuid,
--     p_contact_name text,
--     p_owner_id uuid,
--     p_caller_id uuid,
--     p_new_status text,
--     p_postcode text
-- ) TO authenticated;

-- GRANT EXECUTE ON FUNCTION public.perform_allotments(
--     p_contact_id uuid,
--     p_division_id uuid,
--     p_allotment_weeks int,
--     p_exclusion_weeks int,
--     p_frequency int,
--     p_delayed_days int
-- ) TO authenticated;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."audit_logs" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."v_audit_log_complete" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."user_profiles" FROM PUBLIC; 

REVOKE INSERT, UPDATE, DELETE ON TABLE "public"."countries" FROM PUBLIC;

REVOKE INSERT, UPDATE, DELETE ON TABLE "public"."regions" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."system_settings" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_notes" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."referrer_rating" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_referrer" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_allotment" FROM PUBLIC;

REVOKE INSERT, UPDATE, DELETE ON TABLE "public"."entities" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."entity_settings" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."divisions" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_settings" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_open" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_closed" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."notifications" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."calendar" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."notifications_user" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."organisations" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."user_settings" FROM PUBLIC;

REVOKE SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_days" FROM PUBLIC;



GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."audit_logs" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."v_audit_log_complete" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."user_profiles" TO "authenticated"; 

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."countries" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."regions" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."system_settings" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_notes" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."referrer_rating" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_referrer" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_allotment" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."entities" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."entity_settings" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."divisions" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_settings" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_open" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."division_closed" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."notifications" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."calendar" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."notifications_user" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."organisations" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."user_settings" TO "authenticated";

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."contacts_days" TO "authenticated";


GRANT SELECT ON TABLE "public"."countries" TO anon; --@ did not resolve. Security definer still needed on 'get' funciton
GRANT SELECT ON TABLE "public"."regions" TO anon;
GRANT SELECT ON TABLE "public"."entities" TO anon;
REVOKE SELECT, UPDATE, DELETE ON "public"."holding_user" FROM anon;
REVOKE SELECT, UPDATE, DELETE ON "public"."holding_entity" FROM anon;
GRANT INSERT ON TABLE "public"."holding_user" TO anon;
GRANT INSERT ON TABLE "public"."holding_entity" TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."holding_user" TO "authenticated";
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE "public"."holding_entity" TO "authenticated";
GRANT EXECUTE ON FUNCTION "public"."validate_and_insert_holding"(
    p_email text, p_full_name text, p_phone text, p_country_id uuid, p_region_id uuid,
    p_entity_id uuid, p_entity_name text, p_is_referrer boolean, p_is_head boolean) TO public, anon;

GRANT EXECUTE ON FUNCTION public.approve_new_user(p_holding_user_id uuid, p_auth_id uuid, p_full_name text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.approve_entity(p_head_id uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_holding_users() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_holding_entities() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_holding_combined(p_id uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.delete_holding(p_user_id uuid) TO authenticated;


--
-- Realtime and RLS activated
--

SET row_security = on;

ALTER PUBLICATION "supabase_realtime" OWNER TO "postgres";

--For real-time notification receipt
-- ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."user_profile"; --Not needed in realtime
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."contacts";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."contacts_notes";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."contacts_allotment";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."contacts_days";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."referrer_rating";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."notifications";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."notifications_user";
ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."user_settings";

COMMIT;