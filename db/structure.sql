SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: citext; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS citext WITH SCHEMA public;


--
-- Name: EXTENSION citext; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION citext IS 'data type for case-insensitive character strings';


--
-- Name: pg_trgm; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;


--
-- Name: EXTENSION pg_trgm; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pg_trgm IS 'text similarity measurement and index searching based on trigrams';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id bigint NOT NULL,
    actor_id bigint,
    action text NOT NULL,
    record_type text NOT NULL,
    record_id bigint NOT NULL,
    employee_id bigint,
    changeset jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: audit_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.audit_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: audit_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.audit_logs_id_seq OWNED BY public.audit_logs.id;


--
-- Name: compensation_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.compensation_records (
    id bigint NOT NULL,
    employee_id bigint NOT NULL,
    amount numeric(19,4) NOT NULL,
    currency_code character varying(3) NOT NULL,
    pay_frequency character varying NOT NULL,
    weekly_hours numeric(4,2),
    weeks_per_year numeric(4,2),
    annual_amount numeric(19,4) GENERATED ALWAYS AS (
CASE pay_frequency
    WHEN 'annual'::text THEN amount
    WHEN 'monthly'::text THEN round((amount * (12)::numeric), 4)
    WHEN 'hourly'::text THEN round(((amount * weekly_hours) * weeks_per_year), 4)
    ELSE NULL::numeric
END) STORED,
    effective_on date NOT NULL,
    superseded_on date,
    created_by_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT compensation_records_amount_positive CHECK ((amount > (0)::numeric)),
    CONSTRAINT compensation_records_frequency_factors CHECK (((((pay_frequency)::text = 'hourly'::text) AND (weekly_hours IS NOT NULL) AND (weeks_per_year IS NOT NULL) AND (weekly_hours > (0)::numeric) AND (weekly_hours <= (80)::numeric) AND (weeks_per_year >= (1)::numeric) AND (weeks_per_year <= (52)::numeric)) OR (((pay_frequency)::text = ANY ((ARRAY['annual'::character varying, 'monthly'::character varying])::text[])) AND (weekly_hours IS NULL) AND (weeks_per_year IS NULL)))),
    CONSTRAINT compensation_records_pay_frequency_known CHECK (((pay_frequency)::text = ANY ((ARRAY['annual'::character varying, 'monthly'::character varying, 'hourly'::character varying])::text[]))),
    CONSTRAINT compensation_records_window_ordered CHECK (((superseded_on IS NULL) OR (superseded_on > effective_on)))
);


--
-- Name: compensation_records_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.compensation_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: compensation_records_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.compensation_records_id_seq OWNED BY public.compensation_records.id;


--
-- Name: countries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.countries (
    code character varying(2) NOT NULL,
    name text NOT NULL,
    default_currency_code character varying(3) NOT NULL
);


--
-- Name: currencies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.currencies (
    code character varying(3) NOT NULL,
    name text NOT NULL,
    minor_unit_exponent smallint NOT NULL
);


--
-- Name: departments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.departments (
    id bigint NOT NULL,
    name public.citext NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: departments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.departments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: departments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.departments_id_seq OWNED BY public.departments.id;


--
-- Name: designations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.designations (
    id bigint NOT NULL,
    name public.citext NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: designations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.designations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: designations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.designations_id_seq OWNED BY public.designations.id;


--
-- Name: employees; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.employees (
    id bigint NOT NULL,
    employee_code text NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    email public.citext NOT NULL,
    department_id bigint NOT NULL,
    designation_id bigint NOT NULL,
    country_code character varying(2) NOT NULL,
    joined_on date NOT NULL,
    status character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT employees_status_known CHECK (((status)::text = ANY ((ARRAY['active'::character varying, 'on_leave'::character varying, 'terminated'::character varying])::text[])))
);


--
-- Name: employees_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.employees_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: employees_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.employees_id_seq OWNED BY public.employees.id;


--
-- Name: exchange_rates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.exchange_rates (
    id bigint NOT NULL,
    base_currency character varying(3) NOT NULL,
    quote_currency character varying(3) NOT NULL,
    rate numeric(20,10) NOT NULL,
    as_of date NOT NULL,
    source text NOT NULL,
    created_by_id bigint,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT exchange_rates_rate_positive CHECK ((rate > (0)::numeric))
);


--
-- Name: exchange_rates_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.exchange_rates_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: exchange_rates_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.exchange_rates_id_seq OWNED BY public.exchange_rates.id;


--
-- Name: organization_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organization_settings (
    id bigint NOT NULL,
    reporting_currency character varying(3) NOT NULL,
    default_weeks_per_year numeric(4,2) DEFAULT 52.0 NOT NULL,
    default_weekly_hours numeric(4,2) DEFAULT 40.0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT organization_settings_singleton CHECK ((id = 1))
);


--
-- Name: organization_settings_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.organization_settings_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: organization_settings_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.organization_settings_id_seq OWNED BY public.organization_settings.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id bigint NOT NULL,
    email public.citext NOT NULL,
    encrypted_password character varying NOT NULL,
    name character varying NOT NULL,
    role character varying DEFAULT 'hr_manager'::character varying NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: audit_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs ALTER COLUMN id SET DEFAULT nextval('public.audit_logs_id_seq'::regclass);


--
-- Name: compensation_records id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records ALTER COLUMN id SET DEFAULT nextval('public.compensation_records_id_seq'::regclass);


--
-- Name: departments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.departments ALTER COLUMN id SET DEFAULT nextval('public.departments_id_seq'::regclass);


--
-- Name: designations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.designations ALTER COLUMN id SET DEFAULT nextval('public.designations_id_seq'::regclass);


--
-- Name: employees id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.employees ALTER COLUMN id SET DEFAULT nextval('public.employees_id_seq'::regclass);


--
-- Name: exchange_rates id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.exchange_rates ALTER COLUMN id SET DEFAULT nextval('public.exchange_rates_id_seq'::regclass);


--
-- Name: organization_settings id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_settings ALTER COLUMN id SET DEFAULT nextval('public.organization_settings_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: compensation_records compensation_records_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records
    ADD CONSTRAINT compensation_records_no_overlap EXCLUDE USING gist (employee_id WITH =, daterange(effective_on, superseded_on, '[)'::text) WITH &&);


--
-- Name: compensation_records compensation_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records
    ADD CONSTRAINT compensation_records_pkey PRIMARY KEY (id);


--
-- Name: countries countries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.countries
    ADD CONSTRAINT countries_pkey PRIMARY KEY (code);


--
-- Name: currencies currencies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.currencies
    ADD CONSTRAINT currencies_pkey PRIMARY KEY (code);


--
-- Name: departments departments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.departments
    ADD CONSTRAINT departments_pkey PRIMARY KEY (id);


--
-- Name: designations designations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.designations
    ADD CONSTRAINT designations_pkey PRIMARY KEY (id);


--
-- Name: employees employees_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_pkey PRIMARY KEY (id);


--
-- Name: exchange_rates exchange_rates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.exchange_rates
    ADD CONSTRAINT exchange_rates_pkey PRIMARY KEY (id);


--
-- Name: organization_settings organization_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_settings
    ADD CONSTRAINT organization_settings_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: index_audit_logs_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_logs_on_actor_id ON public.audit_logs USING btree (actor_id);


--
-- Name: index_audit_logs_on_employee_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_logs_on_employee_id ON public.audit_logs USING btree (employee_id);


--
-- Name: index_audit_logs_on_employee_id_and_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_audit_logs_on_employee_id_and_created_at ON public.audit_logs USING btree (employee_id, created_at);


--
-- Name: index_compensation_records_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_compensation_records_on_created_by_id ON public.compensation_records USING btree (created_by_id);


--
-- Name: index_compensation_records_on_employee_and_recent_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_compensation_records_on_employee_and_recent_date ON public.compensation_records USING btree (employee_id, effective_on DESC);


--
-- Name: index_compensation_records_on_employee_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_compensation_records_on_employee_id ON public.compensation_records USING btree (employee_id);


--
-- Name: index_compensation_records_on_employee_id_and_effective_on; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_compensation_records_on_employee_id_and_effective_on ON public.compensation_records USING btree (employee_id, effective_on);


--
-- Name: index_departments_on_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_departments_on_name ON public.departments USING btree (name);


--
-- Name: index_designations_on_name; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_designations_on_name ON public.designations USING btree (name);


--
-- Name: index_employees_on_country_code; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_employees_on_country_code ON public.employees USING btree (country_code);


--
-- Name: index_employees_on_department_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_employees_on_department_id ON public.employees USING btree (department_id);


--
-- Name: index_employees_on_designation_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_employees_on_designation_id ON public.employees USING btree (designation_id);


--
-- Name: index_employees_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_employees_on_email ON public.employees USING btree (email);


--
-- Name: index_employees_on_employee_code; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_employees_on_employee_code ON public.employees USING btree (employee_code);


--
-- Name: index_employees_on_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_employees_on_status ON public.employees USING btree (status);


--
-- Name: index_employees_search; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_employees_search ON public.employees USING gin (lower(((((((first_name || ' '::text) || last_name) || ' '::text) || (email)::text) || ' '::text) || employee_code)) public.gin_trgm_ops);


--
-- Name: index_exchange_rates_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_exchange_rates_on_created_by_id ON public.exchange_rates USING btree (created_by_id);


--
-- Name: index_exchange_rates_on_pair_and_date; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_exchange_rates_on_pair_and_date ON public.exchange_rates USING btree (base_currency, quote_currency, as_of);


--
-- Name: index_one_open_compensation_per_employee; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_one_open_compensation_per_employee ON public.compensation_records USING btree (employee_id) WHERE (superseded_on IS NULL);


--
-- Name: index_open_compensation_on_currency_and_annual_amount; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_open_compensation_on_currency_and_annual_amount ON public.compensation_records USING btree (currency_code, annual_amount) WHERE (superseded_on IS NULL);


--
-- Name: index_users_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_users_on_email ON public.users USING btree (email);


--
-- Name: employees fk_rails_0025f65a97; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT fk_rails_0025f65a97 FOREIGN KEY (department_id) REFERENCES public.departments(id);


--
-- Name: audit_logs fk_rails_1e3b5bab66; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT fk_rails_1e3b5bab66 FOREIGN KEY (employee_id) REFERENCES public.employees(id);


--
-- Name: employees fk_rails_2228d202db; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT fk_rails_2228d202db FOREIGN KEY (designation_id) REFERENCES public.designations(id);


--
-- Name: audit_logs fk_rails_2c3f85fdd5; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT fk_rails_2c3f85fdd5 FOREIGN KEY (actor_id) REFERENCES public.users(id);


--
-- Name: exchange_rates fk_rails_3908165cb0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.exchange_rates
    ADD CONSTRAINT fk_rails_3908165cb0 FOREIGN KEY (created_by_id) REFERENCES public.users(id);


--
-- Name: compensation_records fk_rails_39a5276d48; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records
    ADD CONSTRAINT fk_rails_39a5276d48 FOREIGN KEY (created_by_id) REFERENCES public.users(id);


--
-- Name: compensation_records fk_rails_44caab045b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records
    ADD CONSTRAINT fk_rails_44caab045b FOREIGN KEY (employee_id) REFERENCES public.employees(id);


--
-- Name: compensation_records fk_rails_844fa22354; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.compensation_records
    ADD CONSTRAINT fk_rails_844fa22354 FOREIGN KEY (currency_code) REFERENCES public.currencies(code);


--
-- Name: employees fk_rails_a0cc37789e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT fk_rails_a0cc37789e FOREIGN KEY (country_code) REFERENCES public.countries(code);


--
-- Name: countries fk_rails_b2f024c4a9; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.countries
    ADD CONSTRAINT fk_rails_b2f024c4a9 FOREIGN KEY (default_currency_code) REFERENCES public.currencies(code);


--
-- Name: exchange_rates fk_rails_c593042e32; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.exchange_rates
    ADD CONSTRAINT fk_rails_c593042e32 FOREIGN KEY (quote_currency) REFERENCES public.currencies(code);


--
-- Name: organization_settings fk_rails_da824d1768; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_settings
    ADD CONSTRAINT fk_rails_da824d1768 FOREIGN KEY (reporting_currency) REFERENCES public.currencies(code);


--
-- Name: exchange_rates fk_rails_defa81aa0f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.exchange_rates
    ADD CONSTRAINT fk_rails_defa81aa0f FOREIGN KEY (base_currency) REFERENCES public.currencies(code);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261201120000');

