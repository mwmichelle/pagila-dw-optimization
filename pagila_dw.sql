--
-- PostgreSQL database dump
--

\restrict b8U4I8mDD2WF2AuQYLJn2aeOmxlsK4xoC8qdDXJk5vSdpwWuKy76dKaCXbIdmvS

-- Dumped from database version 18.1
-- Dumped by pg_dump version 18.1

-- Started on 2026-03-11 23:00:27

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
-- TOC entry 6 (class 2615 OID 17408)
-- Name: dw; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA dw;
ALTER SCHEMA dw OWNER TO postgres;

--
-- TOC entry 5 (class 2615 OID 2200)
-- Name: public; Type: SCHEMA; Schema: -; Owner: postgres
--

-- *not* creating schema, since initdb creates it


ALTER SCHEMA public OWNER TO postgres;

--
-- TOC entry 916 (class 1247 OID 16817)
-- Name: bıgınt; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public."bıgınt" AS bigint;


ALTER DOMAIN public."bıgınt" OWNER TO postgres;

--
-- TOC entry 919 (class 1247 OID 16819)
-- Name: mpaa_rating; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.mpaa_rating AS ENUM (
    'G',
    'PG',
    'PG-13',
    'R',
    'NC-17'
);


ALTER TYPE public.mpaa_rating OWNER TO postgres;

--
-- TOC entry 922 (class 1247 OID 16830)
-- Name: year; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.year AS integer
	CONSTRAINT year_check CHECK (((VALUE >= 1901) AND (VALUE <= 2155)));


ALTER DOMAIN public.year OWNER TO postgres;

--
-- TOC entry 275 (class 1255 OID 16832)
-- Name: _group_concat(text, text); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public._group_concat(text, text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $_$
SELECT CASE
  WHEN $2 IS NULL THEN $1
  WHEN $1 IS NULL THEN $2
  ELSE $1 || ', ' || $2
END
$_$;


ALTER FUNCTION public._group_concat(text, text) OWNER TO postgres;

--
-- TOC entry 276 (class 1255 OID 16833)
-- Name: film_in_stock(integer, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.film_in_stock(p_film_id integer, p_store_id integer, OUT p_film_count integer) RETURNS SETOF integer
    LANGUAGE sql
    AS $_$
     SELECT inventory_id
     FROM inventory
     WHERE film_id = $1
     AND store_id = $2
     AND inventory_in_stock(inventory_id);
$_$;


ALTER FUNCTION public.film_in_stock(p_film_id integer, p_store_id integer, OUT p_film_count integer) OWNER TO postgres;

--
-- TOC entry 277 (class 1255 OID 16834)
-- Name: film_not_in_stock(integer, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.film_not_in_stock(p_film_id integer, p_store_id integer, OUT p_film_count integer) RETURNS SETOF integer
    LANGUAGE sql
    AS $_$
    SELECT inventory_id
    FROM inventory
    WHERE film_id = $1
    AND store_id = $2
    AND NOT inventory_in_stock(inventory_id);
$_$;


ALTER FUNCTION public.film_not_in_stock(p_film_id integer, p_store_id integer, OUT p_film_count integer) OWNER TO postgres;

--
-- TOC entry 289 (class 1255 OID 16835)
-- Name: get_customer_balance(integer, timestamp with time zone); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.get_customer_balance(p_customer_id integer, p_effective_date timestamp with time zone) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
       --#OK, WE NEED TO CALCULATE THE CURRENT BALANCE GIVEN A CUSTOMER_ID AND A DATE
       --#THAT WE WANT THE BALANCE TO BE EFFECTIVE FOR. THE BALANCE IS:
       --#   1) RENTAL FEES FOR ALL PREVIOUS RENTALS
       --#   2) ONE DOLLAR FOR EVERY DAY THE PREVIOUS RENTALS ARE OVERDUE
       --#   3) IF A FILM IS MORE THAN RENTAL_DURATION * 2 OVERDUE, CHARGE THE REPLACEMENT_COST
       --#   4) SUBTRACT ALL PAYMENTS MADE BEFORE THE DATE SPECIFIED
DECLARE
    v_rentfees DECIMAL(5,2); --#FEES PAID TO RENT THE VIDEOS INITIALLY
    v_overfees INTEGER;      --#LATE FEES FOR PRIOR RENTALS
    v_payments DECIMAL(5,2); --#SUM OF PAYMENTS MADE PREVIOUSLY
BEGIN
    SELECT COALESCE(SUM(film.rental_rate),0) INTO v_rentfees
    FROM film, inventory, rental
    WHERE film.film_id = inventory.film_id
      AND inventory.inventory_id = rental.inventory_id
      AND rental.rental_date <= p_effective_date
      AND rental.customer_id = p_customer_id;

    SELECT COALESCE(SUM(IF((rental.return_date - rental.rental_date) > (film.rental_duration * '1 day'::interval),
        ((rental.return_date - rental.rental_date) - (film.rental_duration * '1 day'::interval)),0)),0) INTO v_overfees
    FROM rental, inventory, film
    WHERE film.film_id = inventory.film_id
      AND inventory.inventory_id = rental.inventory_id
      AND rental.rental_date <= p_effective_date
      AND rental.customer_id = p_customer_id;

    SELECT COALESCE(SUM(payment.amount),0) INTO v_payments
    FROM payment
    WHERE payment.payment_date <= p_effective_date
    AND payment.customer_id = p_customer_id;

    RETURN v_rentfees + v_overfees - v_payments;
END
$$;


ALTER FUNCTION public.get_customer_balance(p_customer_id integer, p_effective_date timestamp with time zone) OWNER TO postgres;

--
-- TOC entry 290 (class 1255 OID 16836)
-- Name: inventory_held_by_customer(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.inventory_held_by_customer(p_inventory_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_customer_id INTEGER;
BEGIN

  SELECT customer_id INTO v_customer_id
  FROM rental
  WHERE return_date IS NULL
  AND inventory_id = p_inventory_id;

  RETURN v_customer_id;
END $$;


ALTER FUNCTION public.inventory_held_by_customer(p_inventory_id integer) OWNER TO postgres;

--
-- TOC entry 291 (class 1255 OID 16837)
-- Name: inventory_in_stock(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.inventory_in_stock(p_inventory_id integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_rentals INTEGER;
    v_out     INTEGER;
BEGIN
    -- AN ITEM IS IN-STOCK IF THERE ARE EITHER NO ROWS IN THE rental TABLE
    -- FOR THE ITEM OR ALL ROWS HAVE return_date POPULATED

    SELECT count(*) INTO v_rentals
    FROM rental
    WHERE inventory_id = p_inventory_id;

    IF v_rentals = 0 THEN
      RETURN TRUE;
    END IF;

    SELECT COUNT(rental_id) INTO v_out
    FROM inventory LEFT JOIN rental USING(inventory_id)
    WHERE inventory.inventory_id = p_inventory_id
    AND rental.return_date IS NULL;

    IF v_out > 0 THEN
      RETURN FALSE;
    ELSE
      RETURN TRUE;
    END IF;
END $$;


ALTER FUNCTION public.inventory_in_stock(p_inventory_id integer) OWNER TO postgres;

--
-- TOC entry 292 (class 1255 OID 16838)
-- Name: last_day(timestamp with time zone); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.last_day(timestamp with time zone) RETURNS date
    LANGUAGE sql IMMUTABLE STRICT
    AS $_$
  SELECT CASE
    WHEN EXTRACT(MONTH FROM $1) = 12 THEN
      (((EXTRACT(YEAR FROM $1) + 1) operator(pg_catalog.||) '-01-01')::date - INTERVAL '1 day')::date
    ELSE
      ((EXTRACT(YEAR FROM $1) operator(pg_catalog.||) '-' operator(pg_catalog.||) (EXTRACT(MONTH FROM $1) + 1) operator(pg_catalog.||) '-01')::date - INTERVAL '1 day')::date
    END
$_$;


ALTER FUNCTION public.last_day(timestamp with time zone) OWNER TO postgres;

--
-- TOC entry 293 (class 1255 OID 16839)
-- Name: last_updated(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.last_updated() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.last_update = CURRENT_TIMESTAMP;
    RETURN NEW;
END $$;


ALTER FUNCTION public.last_updated() OWNER TO postgres;

--
-- TOC entry 220 (class 1259 OID 16840)
-- Name: customer_customer_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.customer_customer_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.customer_customer_id_seq OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 221 (class 1259 OID 16841)
-- Name: customer; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.customer (
    customer_id integer DEFAULT nextval('public.customer_customer_id_seq'::regclass) NOT NULL,
    store_id integer NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    email text,
    address_id integer NOT NULL,
    activebool boolean DEFAULT true NOT NULL,
    create_date date DEFAULT CURRENT_DATE NOT NULL,
    last_update timestamp with time zone DEFAULT now(),
    active integer
);


ALTER TABLE public.customer OWNER TO postgres;

--
-- TOC entry 294 (class 1255 OID 16857)
-- Name: rewards_report(integer, numeric); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.rewards_report(min_monthly_purchases integer, min_dollar_amount_purchased numeric) RETURNS SETOF public.customer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $_$
DECLARE
    last_month_start DATE;
    last_month_end DATE;
rr RECORD;
tmpSQL TEXT;
BEGIN

    /* Some sanity checks... */
    IF min_monthly_purchases = 0 THEN
        RAISE EXCEPTION 'Minimum monthly purchases parameter must be > 0';
    END IF;
    IF min_dollar_amount_purchased = 0.00 THEN
        RAISE EXCEPTION 'Minimum monthly dollar amount purchased parameter must be > $0.00';
    END IF;

    last_month_start := CURRENT_DATE - '3 month'::interval;
    last_month_start := to_date((extract(YEAR FROM last_month_start) || '-' || extract(MONTH FROM last_month_start) || '-01'),'YYYY-MM-DD');
    last_month_end := LAST_DAY(last_month_start);

    /*
    Create a temporary storage area for Customer IDs.
    */
    CREATE TEMPORARY TABLE tmpCustomer (customer_id INTEGER NOT NULL PRIMARY KEY);

    /*
    Find all customers meeting the monthly purchase requirements
    */

    tmpSQL := 'INSERT INTO tmpCustomer (customer_id)
        SELECT p.customer_id
        FROM payment AS p
        WHERE DATE(p.payment_date) BETWEEN '||quote_literal(last_month_start) ||' AND '|| quote_literal(last_month_end) || '
        GROUP BY customer_id
        HAVING SUM(p.amount) > '|| min_dollar_amount_purchased || '
        AND COUNT(customer_id) > ' ||min_monthly_purchases ;

    EXECUTE tmpSQL;

    /*
    Output ALL customer information of matching rewardees.
    Customize output as needed.
    */
    FOR rr IN EXECUTE 'SELECT c.* FROM tmpCustomer AS t INNER JOIN customer AS c ON t.customer_id = c.customer_id' LOOP
        RETURN NEXT rr;
    END LOOP;

    /* Clean up */
    tmpSQL := 'DROP TABLE tmpCustomer';
    EXECUTE tmpSQL;

RETURN;
END
$_$;


ALTER FUNCTION public.rewards_report(min_monthly_purchases integer, min_dollar_amount_purchased numeric) OWNER TO postgres;

--
-- TOC entry 1047 (class 1255 OID 16858)
-- Name: group_concat(text); Type: AGGREGATE; Schema: public; Owner: postgres
--

CREATE AGGREGATE public.group_concat(text) (
    SFUNC = public._group_concat,
    STYPE = text
);


ALTER AGGREGATE public.group_concat(text) OWNER TO postgres;

--
-- TOC entry 263 (class 1259 OID 17409)
-- Name: dim_customer; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.dim_customer (
    customer_id integer NOT NULL,
    first_name text,
    last_name text,
    email text,
    address text,
    city text,
    country text,
    active integer,
    create_date date
);


ALTER TABLE dw.dim_customer OWNER TO postgres;

--
-- TOC entry 265 (class 1259 OID 17422)
-- Name: dim_date; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.dim_date (
    date_key integer NOT NULL,
    full_date date,
    day integer,
    month integer,
    year integer,
    quarter integer,
    month_name character varying(20),
    day_of_week integer,
    day_name character varying(20)
);


ALTER TABLE dw.dim_date OWNER TO postgres;

--
-- TOC entry 264 (class 1259 OID 17417)
-- Name: dim_film; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.dim_film (
    film_id integer NOT NULL,
    title text,
    description text,
    release_year public.year,
    language character(20),
    rental_duration smallint,
    rental_rate numeric(4,2),
    length smallint,
    replacement_cost numeric(5,2),
    rating public.mpaa_rating,
    category text
);


ALTER TABLE dw.dim_film OWNER TO postgres;

--
-- TOC entry 267 (class 1259 OID 17431)
-- Name: fact_rental; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental (
    rental_key bigint NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
);


ALTER TABLE dw.fact_rental OWNER TO postgres;

--
-- TOC entry 270 (class 1259 OID 17483)
-- Name: fact_rental_part; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental_part (
    rental_key bigint NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone NOT NULL,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
)
PARTITION BY RANGE (rental_date);


ALTER TABLE dw.fact_rental_part OWNER TO postgres;

--
-- TOC entry 269 (class 1259 OID 17482)
-- Name: fact_rental_part_rental_key_seq; Type: SEQUENCE; Schema: dw; Owner: postgres
--

CREATE SEQUENCE dw.fact_rental_part_rental_key_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE dw.fact_rental_part_rental_key_seq OWNER TO postgres;

--
-- TOC entry 5507 (class 0 OID 0)
-- Dependencies: 269
-- Name: fact_rental_part_rental_key_seq; Type: SEQUENCE OWNED BY; Schema: dw; Owner: postgres
--

ALTER SEQUENCE dw.fact_rental_part_rental_key_seq OWNED BY dw.fact_rental_part.rental_key;


--
-- TOC entry 271 (class 1259 OID 17492)
-- Name: fact_rental_2005_05; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental_2005_05 (
    rental_key bigint DEFAULT nextval('dw.fact_rental_part_rental_key_seq'::regclass) CONSTRAINT fact_rental_part_rental_key_not_null NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone CONSTRAINT fact_rental_part_rental_date_not_null NOT NULL,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
);


ALTER TABLE dw.fact_rental_2005_05 OWNER TO postgres;

--
-- TOC entry 272 (class 1259 OID 17501)
-- Name: fact_rental_2005_06; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental_2005_06 (
    rental_key bigint DEFAULT nextval('dw.fact_rental_part_rental_key_seq'::regclass) CONSTRAINT fact_rental_part_rental_key_not_null NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone CONSTRAINT fact_rental_part_rental_date_not_null NOT NULL,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
);


ALTER TABLE dw.fact_rental_2005_06 OWNER TO postgres;

--
-- TOC entry 273 (class 1259 OID 17510)
-- Name: fact_rental_2005_07; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental_2005_07 (
    rental_key bigint DEFAULT nextval('dw.fact_rental_part_rental_key_seq'::regclass) CONSTRAINT fact_rental_part_rental_key_not_null NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone CONSTRAINT fact_rental_part_rental_date_not_null NOT NULL,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
);


ALTER TABLE dw.fact_rental_2005_07 OWNER TO postgres;

--
-- TOC entry 274 (class 1259 OID 17519)
-- Name: fact_rental_2006_02; Type: TABLE; Schema: dw; Owner: postgres
--

CREATE TABLE dw.fact_rental_2006_02 (
    rental_key bigint DEFAULT nextval('dw.fact_rental_part_rental_key_seq'::regclass) CONSTRAINT fact_rental_part_rental_key_not_null NOT NULL,
    rental_id integer,
    customer_id integer,
    film_id integer,
    rental_date timestamp without time zone CONSTRAINT fact_rental_part_rental_date_not_null NOT NULL,
    return_date timestamp without time zone,
    date_key integer,
    store_id integer,
    staff_id integer,
    payment_amount numeric(10,2),
    rental_count integer DEFAULT 1
);


ALTER TABLE dw.fact_rental_2006_02 OWNER TO postgres;

--
-- TOC entry 266 (class 1259 OID 17430)
-- Name: fact_rental_rental_key_seq; Type: SEQUENCE; Schema: dw; Owner: postgres
--

CREATE SEQUENCE dw.fact_rental_rental_key_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE dw.fact_rental_rental_key_seq OWNER TO postgres;

--
-- TOC entry 5508 (class 0 OID 0)
-- Dependencies: 266
-- Name: fact_rental_rental_key_seq; Type: SEQUENCE OWNED BY; Schema: dw; Owner: postgres
--

ALTER SEQUENCE dw.fact_rental_rental_key_seq OWNED BY dw.fact_rental.rental_key;


--
-- TOC entry 268 (class 1259 OID 17463)
-- Name: mv_monthly_sales; Type: MATERIALIZED VIEW; Schema: dw; Owner: postgres
--

CREATE MATERIALIZED VIEW dw.mv_monthly_sales AS
 SELECT dd.year,
    dd.month,
    df.category,
    sum(fr.payment_amount) AS monthly_revenue,
    count(fr.rental_id) AS total_rentals
   FROM ((dw.fact_rental fr
     JOIN dw.dim_date dd ON ((fr.date_key = dd.date_key)))
     JOIN dw.dim_film df ON ((fr.film_id = df.film_id)))
  GROUP BY dd.year, dd.month, df.category
  WITH NO DATA;


ALTER MATERIALIZED VIEW dw.mv_monthly_sales OWNER TO postgres;

--
-- TOC entry 222 (class 1259 OID 16859)
-- Name: actor_actor_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.actor_actor_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.actor_actor_id_seq OWNER TO postgres;

--
-- TOC entry 223 (class 1259 OID 16860)
-- Name: actor; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.actor (
    actor_id integer DEFAULT nextval('public.actor_actor_id_seq'::regclass) NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.actor OWNER TO postgres;

--
-- TOC entry 224 (class 1259 OID 16871)
-- Name: category_category_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.category_category_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.category_category_id_seq OWNER TO postgres;

--
-- TOC entry 225 (class 1259 OID 16872)
-- Name: category; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.category (
    category_id integer DEFAULT nextval('public.category_category_id_seq'::regclass) NOT NULL,
    name text NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.category OWNER TO postgres;

--
-- TOC entry 226 (class 1259 OID 16882)
-- Name: film_film_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.film_film_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.film_film_id_seq OWNER TO postgres;

--
-- TOC entry 227 (class 1259 OID 16883)
-- Name: film; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.film (
    film_id integer DEFAULT nextval('public.film_film_id_seq'::regclass) NOT NULL,
    title text NOT NULL,
    description text,
    release_year public.year,
    language_id integer NOT NULL,
    original_language_id integer,
    rental_duration smallint DEFAULT 3 NOT NULL,
    rental_rate numeric(4,2) DEFAULT 4.99 NOT NULL,
    length smallint,
    replacement_cost numeric(5,2) DEFAULT 19.99 NOT NULL,
    rating public.mpaa_rating DEFAULT 'G'::public.mpaa_rating,
    last_update timestamp with time zone DEFAULT now() NOT NULL,
    special_features text[],
    fulltext tsvector NOT NULL
);


ALTER TABLE public.film OWNER TO postgres;

--
-- TOC entry 228 (class 1259 OID 16902)
-- Name: film_actor; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.film_actor (
    actor_id integer NOT NULL,
    film_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.film_actor OWNER TO postgres;

--
-- TOC entry 229 (class 1259 OID 16909)
-- Name: film_category; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.film_category (
    film_id integer NOT NULL,
    category_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.film_category OWNER TO postgres;

--
-- TOC entry 230 (class 1259 OID 16916)
-- Name: actor_info; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.actor_info AS
 SELECT a.actor_id,
    a.first_name,
    a.last_name,
    public.group_concat(DISTINCT ((c.name || ': '::text) || ( SELECT public.group_concat(f.title) AS group_concat
           FROM ((public.film f
             JOIN public.film_category fc_1 ON ((f.film_id = fc_1.film_id)))
             JOIN public.film_actor fa_1 ON ((f.film_id = fa_1.film_id)))
          WHERE ((fc_1.category_id = c.category_id) AND (fa_1.actor_id = a.actor_id))
          GROUP BY fa_1.actor_id))) AS film_info
   FROM (((public.actor a
     LEFT JOIN public.film_actor fa ON ((a.actor_id = fa.actor_id)))
     LEFT JOIN public.film_category fc ON ((fa.film_id = fc.film_id)))
     LEFT JOIN public.category c ON ((fc.category_id = c.category_id)))
  GROUP BY a.actor_id, a.first_name, a.last_name;


ALTER VIEW public.actor_info OWNER TO postgres;

--
-- TOC entry 231 (class 1259 OID 16921)
-- Name: address_address_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.address_address_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.address_address_id_seq OWNER TO postgres;

--
-- TOC entry 232 (class 1259 OID 16922)
-- Name: address; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.address (
    address_id integer DEFAULT nextval('public.address_address_id_seq'::regclass) NOT NULL,
    address text NOT NULL,
    address2 text,
    district text NOT NULL,
    city_id integer NOT NULL,
    postal_code text,
    phone text NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.address OWNER TO postgres;

--
-- TOC entry 233 (class 1259 OID 16935)
-- Name: city_city_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.city_city_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.city_city_id_seq OWNER TO postgres;

--
-- TOC entry 234 (class 1259 OID 16936)
-- Name: city; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.city (
    city_id integer DEFAULT nextval('public.city_city_id_seq'::regclass) NOT NULL,
    city text NOT NULL,
    country_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.city OWNER TO postgres;

--
-- TOC entry 235 (class 1259 OID 16947)
-- Name: country_country_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.country_country_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.country_country_id_seq OWNER TO postgres;

--
-- TOC entry 236 (class 1259 OID 16948)
-- Name: country; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.country (
    country_id integer DEFAULT nextval('public.country_country_id_seq'::regclass) NOT NULL,
    country text NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.country OWNER TO postgres;

--
-- TOC entry 237 (class 1259 OID 16958)
-- Name: customer_list; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.customer_list AS
 SELECT cu.customer_id AS id,
    ((cu.first_name || ' '::text) || cu.last_name) AS name,
    a.address,
    a.postal_code AS "zip code",
    a.phone,
    city.city,
    country.country,
        CASE
            WHEN cu.activebool THEN 'active'::text
            ELSE ''::text
        END AS notes,
    cu.store_id AS sid
   FROM (((public.customer cu
     JOIN public.address a ON ((cu.address_id = a.address_id)))
     JOIN public.city ON ((a.city_id = city.city_id)))
     JOIN public.country ON ((city.country_id = country.country_id)));


ALTER VIEW public.customer_list OWNER TO postgres;

--
-- TOC entry 238 (class 1259 OID 16963)
-- Name: film_list; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.film_list AS
 SELECT film.film_id AS fid,
    film.title,
    film.description,
    category.name AS category,
    film.rental_rate AS price,
    film.length,
    film.rating,
    public.group_concat(((actor.first_name || ' '::text) || actor.last_name)) AS actors
   FROM ((((public.category
     LEFT JOIN public.film_category ON ((category.category_id = film_category.category_id)))
     LEFT JOIN public.film ON ((film_category.film_id = film.film_id)))
     JOIN public.film_actor ON ((film.film_id = film_actor.film_id)))
     JOIN public.actor ON ((film_actor.actor_id = actor.actor_id)))
  GROUP BY film.film_id, film.title, film.description, category.name, film.rental_rate, film.length, film.rating;


ALTER VIEW public.film_list OWNER TO postgres;

--
-- TOC entry 239 (class 1259 OID 16968)
-- Name: inventory_inventory_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.inventory_inventory_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.inventory_inventory_id_seq OWNER TO postgres;

--
-- TOC entry 240 (class 1259 OID 16969)
-- Name: inventory; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.inventory (
    inventory_id integer DEFAULT nextval('public.inventory_inventory_id_seq'::regclass) NOT NULL,
    film_id integer NOT NULL,
    store_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.inventory OWNER TO postgres;

--
-- TOC entry 241 (class 1259 OID 16978)
-- Name: language_language_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.language_language_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.language_language_id_seq OWNER TO postgres;

--
-- TOC entry 242 (class 1259 OID 16979)
-- Name: language; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.language (
    language_id integer DEFAULT nextval('public.language_language_id_seq'::regclass) NOT NULL,
    name character(20) NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.language OWNER TO postgres;

--
-- TOC entry 243 (class 1259 OID 16987)
-- Name: nicer_but_slower_film_list; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.nicer_but_slower_film_list AS
 SELECT film.film_id AS fid,
    film.title,
    film.description,
    category.name AS category,
    film.rental_rate AS price,
    film.length,
    film.rating,
    public.group_concat((((upper("substring"(actor.first_name, 1, 1)) || lower("substring"(actor.first_name, 2))) || upper("substring"(actor.last_name, 1, 1))) || lower("substring"(actor.last_name, 2)))) AS actors
   FROM ((((public.category
     LEFT JOIN public.film_category ON ((category.category_id = film_category.category_id)))
     LEFT JOIN public.film ON ((film_category.film_id = film.film_id)))
     JOIN public.film_actor ON ((film.film_id = film_actor.film_id)))
     JOIN public.actor ON ((film_actor.actor_id = actor.actor_id)))
  GROUP BY film.film_id, film.title, film.description, category.name, film.rental_rate, film.length, film.rating;


ALTER VIEW public.nicer_but_slower_film_list OWNER TO postgres;

--
-- TOC entry 244 (class 1259 OID 16992)
-- Name: payment_payment_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.payment_payment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.payment_payment_id_seq OWNER TO postgres;

--
-- TOC entry 245 (class 1259 OID 16993)
-- Name: payment; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
)
PARTITION BY RANGE (payment_date);


ALTER TABLE public.payment OWNER TO postgres;

--
-- TOC entry 246 (class 1259 OID 17005)
-- Name: payment_p2022_01; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_01 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_01 OWNER TO postgres;

--
-- TOC entry 247 (class 1259 OID 17015)
-- Name: payment_p2022_02; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_02 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_02 OWNER TO postgres;

--
-- TOC entry 248 (class 1259 OID 17025)
-- Name: payment_p2022_03; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_03 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_03 OWNER TO postgres;

--
-- TOC entry 249 (class 1259 OID 17035)
-- Name: payment_p2022_04; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_04 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_04 OWNER TO postgres;

--
-- TOC entry 250 (class 1259 OID 17045)
-- Name: payment_p2022_05; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_05 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_05 OWNER TO postgres;

--
-- TOC entry 251 (class 1259 OID 17055)
-- Name: payment_p2022_06; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_06 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_06 OWNER TO postgres;

--
-- TOC entry 252 (class 1259 OID 17065)
-- Name: payment_p2022_07; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.payment_p2022_07 (
    payment_id integer DEFAULT nextval('public.payment_payment_id_seq'::regclass) NOT NULL,
    customer_id integer NOT NULL,
    staff_id integer NOT NULL,
    rental_id integer NOT NULL,
    amount numeric(5,2) NOT NULL,
    payment_date timestamp with time zone NOT NULL
);


ALTER TABLE public.payment_p2022_07 OWNER TO postgres;

--
-- TOC entry 253 (class 1259 OID 17075)
-- Name: rental_rental_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.rental_rental_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.rental_rental_id_seq OWNER TO postgres;

--
-- TOC entry 254 (class 1259 OID 17076)
-- Name: rental; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.rental (
    rental_id integer DEFAULT nextval('public.rental_rental_id_seq'::regclass) NOT NULL,
    rental_date timestamp with time zone NOT NULL,
    inventory_id integer NOT NULL,
    customer_id integer NOT NULL,
    return_date timestamp with time zone,
    staff_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.rental OWNER TO postgres;

--
-- TOC entry 255 (class 1259 OID 17087)
-- Name: rental_by_category; Type: MATERIALIZED VIEW; Schema: public; Owner: postgres
--

CREATE MATERIALIZED VIEW public.rental_by_category AS
 SELECT c.name AS category,
    sum(p.amount) AS total_sales
   FROM (((((public.payment p
     JOIN public.rental r ON ((p.rental_id = r.rental_id)))
     JOIN public.inventory i ON ((r.inventory_id = i.inventory_id)))
     JOIN public.film f ON ((i.film_id = f.film_id)))
     JOIN public.film_category fc ON ((f.film_id = fc.film_id)))
     JOIN public.category c ON ((fc.category_id = c.category_id)))
  GROUP BY c.name
  ORDER BY (sum(p.amount)) DESC
  WITH NO DATA;


ALTER MATERIALIZED VIEW public.rental_by_category OWNER TO postgres;

--
-- TOC entry 256 (class 1259 OID 17094)
-- Name: sales_by_film_category; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.sales_by_film_category AS
 SELECT c.name AS category,
    sum(p.amount) AS total_sales
   FROM (((((public.payment p
     JOIN public.rental r ON ((p.rental_id = r.rental_id)))
     JOIN public.inventory i ON ((r.inventory_id = i.inventory_id)))
     JOIN public.film f ON ((i.film_id = f.film_id)))
     JOIN public.film_category fc ON ((f.film_id = fc.film_id)))
     JOIN public.category c ON ((fc.category_id = c.category_id)))
  GROUP BY c.name
  ORDER BY (sum(p.amount)) DESC;


ALTER VIEW public.sales_by_film_category OWNER TO postgres;

--
-- TOC entry 257 (class 1259 OID 17099)
-- Name: staff_staff_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.staff_staff_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.staff_staff_id_seq OWNER TO postgres;

--
-- TOC entry 258 (class 1259 OID 17100)
-- Name: staff; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.staff (
    staff_id integer DEFAULT nextval('public.staff_staff_id_seq'::regclass) NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    address_id integer NOT NULL,
    email text,
    store_id integer NOT NULL,
    active boolean DEFAULT true NOT NULL,
    username text NOT NULL,
    password text,
    last_update timestamp with time zone DEFAULT now() NOT NULL,
    picture bytea
);


ALTER TABLE public.staff OWNER TO postgres;

--
-- TOC entry 259 (class 1259 OID 17116)
-- Name: store_store_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.store_store_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.store_store_id_seq OWNER TO postgres;

--
-- TOC entry 260 (class 1259 OID 17117)
-- Name: store; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.store (
    store_id integer DEFAULT nextval('public.store_store_id_seq'::regclass) NOT NULL,
    manager_staff_id integer NOT NULL,
    address_id integer NOT NULL,
    last_update timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.store OWNER TO postgres;

--
-- TOC entry 261 (class 1259 OID 17126)
-- Name: sales_by_store; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.sales_by_store AS
 SELECT ((c.city || ','::text) || cy.country) AS store,
    ((m.first_name || ' '::text) || m.last_name) AS manager,
    sum(p.amount) AS total_sales
   FROM (((((((public.payment p
     JOIN public.rental r ON ((p.rental_id = r.rental_id)))
     JOIN public.inventory i ON ((r.inventory_id = i.inventory_id)))
     JOIN public.store s ON ((i.store_id = s.store_id)))
     JOIN public.address a ON ((s.address_id = a.address_id)))
     JOIN public.city c ON ((a.city_id = c.city_id)))
     JOIN public.country cy ON ((c.country_id = cy.country_id)))
     JOIN public.staff m ON ((s.manager_staff_id = m.staff_id)))
  GROUP BY cy.country, c.city, s.store_id, m.first_name, m.last_name
  ORDER BY cy.country, c.city;


ALTER VIEW public.sales_by_store OWNER TO postgres;

--
-- TOC entry 262 (class 1259 OID 17131)
-- Name: staff_list; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.staff_list AS
 SELECT s.staff_id AS id,
    ((s.first_name || ' '::text) || s.last_name) AS name,
    a.address,
    a.postal_code AS "zip code",
    a.phone,
    city.city,
    country.country,
    s.store_id AS sid
   FROM (((public.staff s
     JOIN public.address a ON ((s.address_id = a.address_id)))
     JOIN public.city ON ((a.city_id = city.city_id)))
     JOIN public.country ON ((city.country_id = country.country_id)));


ALTER VIEW public.staff_list OWNER TO postgres;

--
-- TOC entry 5054 (class 0 OID 0)
-- Name: fact_rental_2005_05; Type: TABLE ATTACH; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part ATTACH PARTITION dw.fact_rental_2005_05 FOR VALUES FROM ('2005-05-01 00:00:00') TO ('2005-06-01 00:00:00');


--
-- TOC entry 5055 (class 0 OID 0)
-- Name: fact_rental_2005_06; Type: TABLE ATTACH; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part ATTACH PARTITION dw.fact_rental_2005_06 FOR VALUES FROM ('2005-06-01 00:00:00') TO ('2005-07-01 00:00:00');


--
-- TOC entry 5056 (class 0 OID 0)
-- Name: fact_rental_2005_07; Type: TABLE ATTACH; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part ATTACH PARTITION dw.fact_rental_2005_07 FOR VALUES FROM ('2005-07-01 00:00:00') TO ('2005-08-01 00:00:00');


--
-- TOC entry 5057 (class 0 OID 0)
-- Name: fact_rental_2006_02; Type: TABLE ATTACH; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part ATTACH PARTITION dw.fact_rental_2006_02 FOR VALUES FROM ('2006-02-01 00:00:00') TO ('2006-03-01 00:00:00');


--
-- TOC entry 5047 (class 0 OID 0)
-- Name: payment_p2022_01; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_01 FOR VALUES FROM ('2022-01-01 03:00:00+03') TO ('2022-02-01 03:00:00+03');


--
-- TOC entry 5048 (class 0 OID 0)
-- Name: payment_p2022_02; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_02 FOR VALUES FROM ('2022-02-01 03:00:00+03') TO ('2022-03-01 03:00:00+03');


--
-- TOC entry 5049 (class 0 OID 0)
-- Name: payment_p2022_03; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_03 FOR VALUES FROM ('2022-03-01 03:00:00+03') TO ('2022-04-01 03:00:00+03');


--
-- TOC entry 5050 (class 0 OID 0)
-- Name: payment_p2022_04; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_04 FOR VALUES FROM ('2022-04-01 03:00:00+03') TO ('2022-05-01 03:00:00+03');


--
-- TOC entry 5051 (class 0 OID 0)
-- Name: payment_p2022_05; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_05 FOR VALUES FROM ('2022-05-01 03:00:00+03') TO ('2022-06-01 03:00:00+03');


--
-- TOC entry 5052 (class 0 OID 0)
-- Name: payment_p2022_06; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_06 FOR VALUES FROM ('2022-06-01 03:00:00+03') TO ('2022-07-01 03:00:00+03');


--
-- TOC entry 5053 (class 0 OID 0)
-- Name: payment_p2022_07; Type: TABLE ATTACH; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment ATTACH PARTITION public.payment_p2022_07 FOR VALUES FROM ('2022-07-01 03:00:00+03') TO ('2022-08-01 03:00:00+03');


--
-- TOC entry 5099 (class 2604 OID 17434)
-- Name: fact_rental rental_key; Type: DEFAULT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental ALTER COLUMN rental_key SET DEFAULT nextval('dw.fact_rental_rental_key_seq'::regclass);


--
-- TOC entry 5101 (class 2604 OID 17486)
-- Name: fact_rental_part rental_key; Type: DEFAULT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part ALTER COLUMN rental_key SET DEFAULT nextval('dw.fact_rental_part_rental_key_seq'::regclass);


--
-- TOC entry 5490 (class 0 OID 17409)
-- Dependencies: 263
-- Data for Name: dim_customer; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.dim_customer (customer_id, first_name, last_name, email, address, city, country, active, create_date) FROM stdin;
\.


--
-- TOC entry 5492 (class 0 OID 17422)
-- Dependencies: 265
-- Data for Name: dim_date; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.dim_date (date_key, full_date, day, month, year, quarter, month_name, day_of_week, day_name) FROM stdin;
\.


--
-- TOC entry 5491 (class 0 OID 17417)
-- Dependencies: 264
-- Data for Name: dim_film; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.dim_film (film_id, title, description, release_year, language, rental_duration, rental_rate, length, replacement_cost, rating, category) FROM stdin;
\.


--
-- TOC entry 5494 (class 0 OID 17431)
-- Dependencies: 267
-- Data for Name: fact_rental; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.fact_rental (rental_key, rental_id, customer_id, film_id, rental_date, return_date, date_key, store_id, staff_id, payment_amount, rental_count) FROM stdin;
\.


--
-- TOC entry 5497 (class 0 OID 17492)
-- Dependencies: 271
-- Data for Name: fact_rental_2005_05; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.fact_rental_2005_05 (rental_key, rental_id, customer_id, film_id, rental_date, return_date, date_key, store_id, staff_id, payment_amount, rental_count) FROM stdin;
\.


--
-- TOC entry 5498 (class 0 OID 17501)
-- Dependencies: 272
-- Data for Name: fact_rental_2005_06; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.fact_rental_2005_06 (rental_key, rental_id, customer_id, film_id, rental_date, return_date, date_key, store_id, staff_id, payment_amount, rental_count) FROM stdin;
\.


--
-- TOC entry 5499 (class 0 OID 17510)
-- Dependencies: 273
-- Data for Name: fact_rental_2005_07; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.fact_rental_2005_07 (rental_key, rental_id, customer_id, film_id, rental_date, return_date, date_key, store_id, staff_id, payment_amount, rental_count) FROM stdin;
\.


--
-- TOC entry 5500 (class 0 OID 17519)
-- Dependencies: 274
-- Data for Name: fact_rental_2006_02; Type: TABLE DATA; Schema: dw; Owner: postgres
--

COPY dw.fact_rental_2006_02 (rental_key, rental_id, customer_id, film_id, rental_date, return_date, date_key, store_id, staff_id, payment_amount, rental_count) FROM stdin;
\.


--
-- TOC entry 5458 (class 0 OID 16860)
-- Dependencies: 223
-- Data for Name: actor; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.actor (actor_id, first_name, last_name, last_update) FROM stdin;
\.


--
-- TOC entry 5466 (class 0 OID 16922)
-- Dependencies: 232
-- Data for Name: address; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.address (address_id, address, address2, district, city_id, postal_code, phone, last_update) FROM stdin;
\.


--
-- TOC entry 5460 (class 0 OID 16872)
-- Dependencies: 225
-- Data for Name: category; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.category (category_id, name, last_update) FROM stdin;
\.


--
-- TOC entry 5468 (class 0 OID 16936)
-- Dependencies: 234
-- Data for Name: city; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.city (city_id, city, country_id, last_update) FROM stdin;
\.


--
-- TOC entry 5470 (class 0 OID 16948)
-- Dependencies: 236
-- Data for Name: country; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.country (country_id, country, last_update) FROM stdin;
\.


--
-- TOC entry 5456 (class 0 OID 16841)
-- Dependencies: 221
-- Data for Name: customer; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.customer (customer_id, store_id, first_name, last_name, email, address_id, activebool, create_date, last_update, active) FROM stdin;
\.


--
-- TOC entry 5462 (class 0 OID 16883)
-- Dependencies: 227
-- Data for Name: film; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.film (film_id, title, description, release_year, language_id, original_language_id, rental_duration, rental_rate, length, replacement_cost, rating, last_update, special_features, fulltext) FROM stdin;
\.


--
-- TOC entry 5463 (class 0 OID 16902)
-- Dependencies: 228
-- Data for Name: film_actor; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.film_actor (actor_id, film_id, last_update) FROM stdin;
\.


--
-- TOC entry 5464 (class 0 OID 16909)
-- Dependencies: 229
-- Data for Name: film_category; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.film_category (film_id, category_id, last_update) FROM stdin;
\.


--
-- TOC entry 5472 (class 0 OID 16969)
-- Dependencies: 240
-- Data for Name: inventory; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.inventory (inventory_id, film_id, store_id, last_update) FROM stdin;
\.


--
-- TOC entry 5474 (class 0 OID 16979)
-- Dependencies: 242
-- Data for Name: language; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.language (language_id, name, last_update) FROM stdin;
\.


--
-- TOC entry 5476 (class 0 OID 17005)
-- Dependencies: 246
-- Data for Name: payment_p2022_01; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_01 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5477 (class 0 OID 17015)
-- Dependencies: 247
-- Data for Name: payment_p2022_02; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_02 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5478 (class 0 OID 17025)
-- Dependencies: 248
-- Data for Name: payment_p2022_03; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_03 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5479 (class 0 OID 17035)
-- Dependencies: 249
-- Data for Name: payment_p2022_04; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_04 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5480 (class 0 OID 17045)
-- Dependencies: 250
-- Data for Name: payment_p2022_05; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_05 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5481 (class 0 OID 17055)
-- Dependencies: 251
-- Data for Name: payment_p2022_06; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_06 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5482 (class 0 OID 17065)
-- Dependencies: 252
-- Data for Name: payment_p2022_07; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.payment_p2022_07 (payment_id, customer_id, staff_id, rental_id, amount, payment_date) FROM stdin;
\.


--
-- TOC entry 5484 (class 0 OID 17076)
-- Dependencies: 254
-- Data for Name: rental; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.rental (rental_id, rental_date, inventory_id, customer_id, return_date, staff_id, last_update) FROM stdin;
\.


--
-- TOC entry 5487 (class 0 OID 17100)
-- Dependencies: 258
-- Data for Name: staff; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.staff (staff_id, first_name, last_name, address_id, email, store_id, active, username, password, last_update, picture) FROM stdin;
\.


--
-- TOC entry 5489 (class 0 OID 17117)
-- Dependencies: 260
-- Data for Name: store; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.store (store_id, manager_staff_id, address_id, last_update) FROM stdin;
\.


--
-- TOC entry 5509 (class 0 OID 0)
-- Dependencies: 269
-- Name: fact_rental_part_rental_key_seq; Type: SEQUENCE SET; Schema: dw; Owner: postgres
--

SELECT pg_catalog.setval('dw.fact_rental_part_rental_key_seq', 1, false);


--
-- TOC entry 5510 (class 0 OID 0)
-- Dependencies: 266
-- Name: fact_rental_rental_key_seq; Type: SEQUENCE SET; Schema: dw; Owner: postgres
--

SELECT pg_catalog.setval('dw.fact_rental_rental_key_seq', 1, false);


--
-- TOC entry 5511 (class 0 OID 0)
-- Dependencies: 222
-- Name: actor_actor_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.actor_actor_id_seq', 1, false);


--
-- TOC entry 5512 (class 0 OID 0)
-- Dependencies: 231
-- Name: address_address_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.address_address_id_seq', 1, false);


--
-- TOC entry 5513 (class 0 OID 0)
-- Dependencies: 224
-- Name: category_category_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.category_category_id_seq', 1, false);


--
-- TOC entry 5514 (class 0 OID 0)
-- Dependencies: 233
-- Name: city_city_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.city_city_id_seq', 1, false);


--
-- TOC entry 5515 (class 0 OID 0)
-- Dependencies: 235
-- Name: country_country_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.country_country_id_seq', 1, false);


--
-- TOC entry 5516 (class 0 OID 0)
-- Dependencies: 220
-- Name: customer_customer_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.customer_customer_id_seq', 1, false);


--
-- TOC entry 5517 (class 0 OID 0)
-- Dependencies: 226
-- Name: film_film_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.film_film_id_seq', 1, false);


--
-- TOC entry 5518 (class 0 OID 0)
-- Dependencies: 239
-- Name: inventory_inventory_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.inventory_inventory_id_seq', 1, false);


--
-- TOC entry 5519 (class 0 OID 0)
-- Dependencies: 241
-- Name: language_language_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.language_language_id_seq', 1, false);


--
-- TOC entry 5520 (class 0 OID 0)
-- Dependencies: 244
-- Name: payment_payment_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.payment_payment_id_seq', 1, false);


--
-- TOC entry 5521 (class 0 OID 0)
-- Dependencies: 253
-- Name: rental_rental_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.rental_rental_id_seq', 1, false);


--
-- TOC entry 5522 (class 0 OID 0)
-- Dependencies: 257
-- Name: staff_staff_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.staff_staff_id_seq', 1, false);


--
-- TOC entry 5523 (class 0 OID 0)
-- Dependencies: 259
-- Name: store_store_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.store_store_id_seq', 1, false);


--
-- TOC entry 5190 (class 2606 OID 17416)
-- Name: dim_customer dim_customer_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.dim_customer
    ADD CONSTRAINT dim_customer_pkey PRIMARY KEY (customer_id);


--
-- TOC entry 5194 (class 2606 OID 17429)
-- Name: dim_date dim_date_full_date_key; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.dim_date
    ADD CONSTRAINT dim_date_full_date_key UNIQUE (full_date);


--
-- TOC entry 5196 (class 2606 OID 17427)
-- Name: dim_date dim_date_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.dim_date
    ADD CONSTRAINT dim_date_pkey PRIMARY KEY (date_key);


--
-- TOC entry 5192 (class 2606 OID 17451)
-- Name: dim_film dim_film_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.dim_film
    ADD CONSTRAINT dim_film_pkey PRIMARY KEY (film_id);


--
-- TOC entry 5207 (class 2606 OID 17491)
-- Name: fact_rental_part fact_rental_part_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_part
    ADD CONSTRAINT fact_rental_part_pkey PRIMARY KEY (rental_key, rental_date);


--
-- TOC entry 5212 (class 2606 OID 17498)
-- Name: fact_rental_2005_05 fact_rental_2005_05_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_2005_05
    ADD CONSTRAINT fact_rental_2005_05_pkey PRIMARY KEY (rental_key, rental_date);


--
-- TOC entry 5216 (class 2606 OID 17507)
-- Name: fact_rental_2005_06 fact_rental_2005_06_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_2005_06
    ADD CONSTRAINT fact_rental_2005_06_pkey PRIMARY KEY (rental_key, rental_date);


--
-- TOC entry 5220 (class 2606 OID 17516)
-- Name: fact_rental_2005_07 fact_rental_2005_07_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_2005_07
    ADD CONSTRAINT fact_rental_2005_07_pkey PRIMARY KEY (rental_key, rental_date);


--
-- TOC entry 5224 (class 2606 OID 17525)
-- Name: fact_rental_2006_02 fact_rental_2006_02_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental_2006_02
    ADD CONSTRAINT fact_rental_2006_02_pkey PRIMARY KEY (rental_key, rental_date);


--
-- TOC entry 5199 (class 2606 OID 17438)
-- Name: fact_rental fact_rental_pkey; Type: CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental
    ADD CONSTRAINT fact_rental_pkey PRIMARY KEY (rental_key);


--
-- TOC entry 5117 (class 2606 OID 17151)
-- Name: actor actor_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.actor
    ADD CONSTRAINT actor_pkey PRIMARY KEY (actor_id);


--
-- TOC entry 5133 (class 2606 OID 17153)
-- Name: address address_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.address
    ADD CONSTRAINT address_pkey PRIMARY KEY (address_id);


--
-- TOC entry 5120 (class 2606 OID 17155)
-- Name: category category_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.category
    ADD CONSTRAINT category_pkey PRIMARY KEY (category_id);


--
-- TOC entry 5136 (class 2606 OID 17157)
-- Name: city city_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.city
    ADD CONSTRAINT city_pkey PRIMARY KEY (city_id);


--
-- TOC entry 5139 (class 2606 OID 17159)
-- Name: country country_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.country
    ADD CONSTRAINT country_pkey PRIMARY KEY (country_id);


--
-- TOC entry 5112 (class 2606 OID 17161)
-- Name: customer customer_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customer
    ADD CONSTRAINT customer_pkey PRIMARY KEY (customer_id);


--
-- TOC entry 5128 (class 2606 OID 17163)
-- Name: film_actor film_actor_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_actor
    ADD CONSTRAINT film_actor_pkey PRIMARY KEY (actor_id, film_id);


--
-- TOC entry 5131 (class 2606 OID 17165)
-- Name: film_category film_category_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_category
    ADD CONSTRAINT film_category_pkey PRIMARY KEY (film_id, category_id);


--
-- TOC entry 5123 (class 2606 OID 17167)
-- Name: film film_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film
    ADD CONSTRAINT film_pkey PRIMARY KEY (film_id);


--
-- TOC entry 5142 (class 2606 OID 17169)
-- Name: inventory inventory_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_pkey PRIMARY KEY (inventory_id);


--
-- TOC entry 5144 (class 2606 OID 17171)
-- Name: language language_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.language
    ADD CONSTRAINT language_pkey PRIMARY KEY (language_id);


--
-- TOC entry 5146 (class 2606 OID 17004)
-- Name: payment payment_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment
    ADD CONSTRAINT payment_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5151 (class 2606 OID 17137)
-- Name: payment_p2022_01 payment_p2022_01_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_01
    ADD CONSTRAINT payment_p2022_01_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5156 (class 2606 OID 17139)
-- Name: payment_p2022_02 payment_p2022_02_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_02
    ADD CONSTRAINT payment_p2022_02_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5161 (class 2606 OID 17141)
-- Name: payment_p2022_03 payment_p2022_03_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_03
    ADD CONSTRAINT payment_p2022_03_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5166 (class 2606 OID 17143)
-- Name: payment_p2022_04 payment_p2022_04_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_04
    ADD CONSTRAINT payment_p2022_04_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5171 (class 2606 OID 17145)
-- Name: payment_p2022_05 payment_p2022_05_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_05
    ADD CONSTRAINT payment_p2022_05_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5176 (class 2606 OID 17147)
-- Name: payment_p2022_06 payment_p2022_06_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_06
    ADD CONSTRAINT payment_p2022_06_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5178 (class 2606 OID 17149)
-- Name: payment_p2022_07 payment_p2022_07_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_07
    ADD CONSTRAINT payment_p2022_07_pkey PRIMARY KEY (payment_date, payment_id);


--
-- TOC entry 5182 (class 2606 OID 17173)
-- Name: rental rental_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rental
    ADD CONSTRAINT rental_pkey PRIMARY KEY (rental_id);


--
-- TOC entry 5185 (class 2606 OID 17175)
-- Name: staff staff_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.staff
    ADD CONSTRAINT staff_pkey PRIMARY KEY (staff_id);


--
-- TOC entry 5188 (class 2606 OID 17177)
-- Name: store store_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.store
    ADD CONSTRAINT store_pkey PRIMARY KEY (store_id);


--
-- TOC entry 5208 (class 1259 OID 17528)
-- Name: idx_fact_rental_part_customer_id; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_part_customer_id ON ONLY dw.fact_rental_part USING btree (customer_id);


--
-- TOC entry 5210 (class 1259 OID 17529)
-- Name: fact_rental_2005_05_customer_id_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_05_customer_id_idx ON dw.fact_rental_2005_05 USING btree (customer_id);


--
-- TOC entry 5209 (class 1259 OID 17533)
-- Name: idx_fact_rental_part_rental_date; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_part_rental_date ON ONLY dw.fact_rental_part USING btree (rental_date);


--
-- TOC entry 5213 (class 1259 OID 17534)
-- Name: fact_rental_2005_05_rental_date_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_05_rental_date_idx ON dw.fact_rental_2005_05 USING btree (rental_date);


--
-- TOC entry 5214 (class 1259 OID 17530)
-- Name: fact_rental_2005_06_customer_id_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_06_customer_id_idx ON dw.fact_rental_2005_06 USING btree (customer_id);


--
-- TOC entry 5217 (class 1259 OID 17535)
-- Name: fact_rental_2005_06_rental_date_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_06_rental_date_idx ON dw.fact_rental_2005_06 USING btree (rental_date);


--
-- TOC entry 5218 (class 1259 OID 17531)
-- Name: fact_rental_2005_07_customer_id_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_07_customer_id_idx ON dw.fact_rental_2005_07 USING btree (customer_id);


--
-- TOC entry 5221 (class 1259 OID 17536)
-- Name: fact_rental_2005_07_rental_date_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2005_07_rental_date_idx ON dw.fact_rental_2005_07 USING btree (rental_date);


--
-- TOC entry 5222 (class 1259 OID 17532)
-- Name: fact_rental_2006_02_customer_id_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2006_02_customer_id_idx ON dw.fact_rental_2006_02 USING btree (customer_id);


--
-- TOC entry 5225 (class 1259 OID 17537)
-- Name: fact_rental_2006_02_rental_date_idx; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX fact_rental_2006_02_rental_date_idx ON dw.fact_rental_2006_02 USING btree (rental_date);


--
-- TOC entry 5197 (class 1259 OID 17461)
-- Name: idx_dim_date_full_date; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_dim_date_full_date ON dw.dim_date USING btree (full_date);


--
-- TOC entry 5200 (class 1259 OID 17462)
-- Name: idx_fact_rental_customer_date; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_customer_date ON dw.fact_rental USING btree (customer_id, rental_date);


--
-- TOC entry 5201 (class 1259 OID 17457)
-- Name: idx_fact_rental_customer_id; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_customer_id ON dw.fact_rental USING btree (customer_id);


--
-- TOC entry 5202 (class 1259 OID 17459)
-- Name: idx_fact_rental_date_key; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_date_key ON dw.fact_rental USING btree (date_key);


--
-- TOC entry 5203 (class 1259 OID 17458)
-- Name: idx_fact_rental_film_id; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_film_id ON dw.fact_rental USING btree (film_id);


--
-- TOC entry 5204 (class 1259 OID 17460)
-- Name: idx_fact_rental_rental_date; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_fact_rental_rental_date ON dw.fact_rental USING btree (rental_date);


--
-- TOC entry 5205 (class 1259 OID 17475)
-- Name: idx_mv_monthly_sales_year_month; Type: INDEX; Schema: dw; Owner: postgres
--

CREATE INDEX idx_mv_monthly_sales_year_month ON dw.mv_monthly_sales USING btree (year, month);


--
-- TOC entry 5121 (class 1259 OID 17178)
-- Name: film_fulltext_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX film_fulltext_idx ON public.film USING gist (fulltext);


--
-- TOC entry 5118 (class 1259 OID 17179)
-- Name: idx_actor_last_name; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_actor_last_name ON public.actor USING btree (last_name);


--
-- TOC entry 5113 (class 1259 OID 17180)
-- Name: idx_fk_address_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_address_id ON public.customer USING btree (address_id);


--
-- TOC entry 5134 (class 1259 OID 17181)
-- Name: idx_fk_city_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_city_id ON public.address USING btree (city_id);


--
-- TOC entry 5137 (class 1259 OID 17182)
-- Name: idx_fk_country_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_country_id ON public.city USING btree (country_id);


--
-- TOC entry 5129 (class 1259 OID 17183)
-- Name: idx_fk_film_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_film_id ON public.film_actor USING btree (film_id);


--
-- TOC entry 5179 (class 1259 OID 17184)
-- Name: idx_fk_inventory_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_inventory_id ON public.rental USING btree (inventory_id);


--
-- TOC entry 5124 (class 1259 OID 17185)
-- Name: idx_fk_language_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_language_id ON public.film USING btree (language_id);


--
-- TOC entry 5125 (class 1259 OID 17186)
-- Name: idx_fk_original_language_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_original_language_id ON public.film USING btree (original_language_id);


--
-- TOC entry 5147 (class 1259 OID 17187)
-- Name: idx_fk_payment_p2022_01_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_01_customer_id ON public.payment_p2022_01 USING btree (customer_id);


--
-- TOC entry 5148 (class 1259 OID 17188)
-- Name: idx_fk_payment_p2022_01_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_01_staff_id ON public.payment_p2022_01 USING btree (staff_id);


--
-- TOC entry 5152 (class 1259 OID 17189)
-- Name: idx_fk_payment_p2022_02_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_02_customer_id ON public.payment_p2022_02 USING btree (customer_id);


--
-- TOC entry 5153 (class 1259 OID 17190)
-- Name: idx_fk_payment_p2022_02_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_02_staff_id ON public.payment_p2022_02 USING btree (staff_id);


--
-- TOC entry 5157 (class 1259 OID 17191)
-- Name: idx_fk_payment_p2022_03_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_03_customer_id ON public.payment_p2022_03 USING btree (customer_id);


--
-- TOC entry 5158 (class 1259 OID 17192)
-- Name: idx_fk_payment_p2022_03_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_03_staff_id ON public.payment_p2022_03 USING btree (staff_id);


--
-- TOC entry 5162 (class 1259 OID 17193)
-- Name: idx_fk_payment_p2022_04_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_04_customer_id ON public.payment_p2022_04 USING btree (customer_id);


--
-- TOC entry 5163 (class 1259 OID 17194)
-- Name: idx_fk_payment_p2022_04_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_04_staff_id ON public.payment_p2022_04 USING btree (staff_id);


--
-- TOC entry 5167 (class 1259 OID 17195)
-- Name: idx_fk_payment_p2022_05_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_05_customer_id ON public.payment_p2022_05 USING btree (customer_id);


--
-- TOC entry 5168 (class 1259 OID 17196)
-- Name: idx_fk_payment_p2022_05_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_05_staff_id ON public.payment_p2022_05 USING btree (staff_id);


--
-- TOC entry 5172 (class 1259 OID 17197)
-- Name: idx_fk_payment_p2022_06_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_06_customer_id ON public.payment_p2022_06 USING btree (customer_id);


--
-- TOC entry 5173 (class 1259 OID 17198)
-- Name: idx_fk_payment_p2022_06_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_payment_p2022_06_staff_id ON public.payment_p2022_06 USING btree (staff_id);


--
-- TOC entry 5114 (class 1259 OID 17199)
-- Name: idx_fk_store_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_fk_store_id ON public.customer USING btree (store_id);


--
-- TOC entry 5115 (class 1259 OID 17200)
-- Name: idx_last_name; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_last_name ON public.customer USING btree (last_name);


--
-- TOC entry 5140 (class 1259 OID 17201)
-- Name: idx_store_id_film_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_store_id_film_id ON public.inventory USING btree (store_id, film_id);


--
-- TOC entry 5126 (class 1259 OID 17202)
-- Name: idx_title; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_title ON public.film USING btree (title);


--
-- TOC entry 5186 (class 1259 OID 17203)
-- Name: idx_unq_manager_staff_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX idx_unq_manager_staff_id ON public.store USING btree (manager_staff_id);


--
-- TOC entry 5180 (class 1259 OID 17204)
-- Name: idx_unq_rental_rental_date_inventory_id_customer_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX idx_unq_rental_rental_date_inventory_id_customer_id ON public.rental USING btree (rental_date, inventory_id, customer_id);


--
-- TOC entry 5149 (class 1259 OID 17205)
-- Name: payment_p2022_01_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_01_customer_id_idx ON public.payment_p2022_01 USING btree (customer_id);


--
-- TOC entry 5154 (class 1259 OID 17206)
-- Name: payment_p2022_02_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_02_customer_id_idx ON public.payment_p2022_02 USING btree (customer_id);


--
-- TOC entry 5159 (class 1259 OID 17207)
-- Name: payment_p2022_03_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_03_customer_id_idx ON public.payment_p2022_03 USING btree (customer_id);


--
-- TOC entry 5164 (class 1259 OID 17208)
-- Name: payment_p2022_04_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_04_customer_id_idx ON public.payment_p2022_04 USING btree (customer_id);


--
-- TOC entry 5169 (class 1259 OID 17209)
-- Name: payment_p2022_05_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_05_customer_id_idx ON public.payment_p2022_05 USING btree (customer_id);


--
-- TOC entry 5174 (class 1259 OID 17210)
-- Name: payment_p2022_06_customer_id_idx; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX payment_p2022_06_customer_id_idx ON public.payment_p2022_06 USING btree (customer_id);


--
-- TOC entry 5183 (class 1259 OID 17211)
-- Name: rental_category; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX rental_category ON public.rental_by_category USING btree (category);


--
-- TOC entry 5233 (class 0 OID 0)
-- Name: fact_rental_2005_05_customer_id_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_customer_id ATTACH PARTITION dw.fact_rental_2005_05_customer_id_idx;


--
-- TOC entry 5234 (class 0 OID 0)
-- Name: fact_rental_2005_05_pkey; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.fact_rental_part_pkey ATTACH PARTITION dw.fact_rental_2005_05_pkey;


--
-- TOC entry 5235 (class 0 OID 0)
-- Name: fact_rental_2005_05_rental_date_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_rental_date ATTACH PARTITION dw.fact_rental_2005_05_rental_date_idx;


--
-- TOC entry 5236 (class 0 OID 0)
-- Name: fact_rental_2005_06_customer_id_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_customer_id ATTACH PARTITION dw.fact_rental_2005_06_customer_id_idx;


--
-- TOC entry 5237 (class 0 OID 0)
-- Name: fact_rental_2005_06_pkey; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.fact_rental_part_pkey ATTACH PARTITION dw.fact_rental_2005_06_pkey;


--
-- TOC entry 5238 (class 0 OID 0)
-- Name: fact_rental_2005_06_rental_date_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_rental_date ATTACH PARTITION dw.fact_rental_2005_06_rental_date_idx;


--
-- TOC entry 5239 (class 0 OID 0)
-- Name: fact_rental_2005_07_customer_id_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_customer_id ATTACH PARTITION dw.fact_rental_2005_07_customer_id_idx;


--
-- TOC entry 5240 (class 0 OID 0)
-- Name: fact_rental_2005_07_pkey; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.fact_rental_part_pkey ATTACH PARTITION dw.fact_rental_2005_07_pkey;


--
-- TOC entry 5241 (class 0 OID 0)
-- Name: fact_rental_2005_07_rental_date_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_rental_date ATTACH PARTITION dw.fact_rental_2005_07_rental_date_idx;


--
-- TOC entry 5242 (class 0 OID 0)
-- Name: fact_rental_2006_02_customer_id_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_customer_id ATTACH PARTITION dw.fact_rental_2006_02_customer_id_idx;


--
-- TOC entry 5243 (class 0 OID 0)
-- Name: fact_rental_2006_02_pkey; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.fact_rental_part_pkey ATTACH PARTITION dw.fact_rental_2006_02_pkey;


--
-- TOC entry 5244 (class 0 OID 0)
-- Name: fact_rental_2006_02_rental_date_idx; Type: INDEX ATTACH; Schema: dw; Owner: postgres
--

ALTER INDEX dw.idx_fact_rental_part_rental_date ATTACH PARTITION dw.fact_rental_2006_02_rental_date_idx;


--
-- TOC entry 5226 (class 0 OID 0)
-- Name: payment_p2022_01_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_01_pkey;


--
-- TOC entry 5227 (class 0 OID 0)
-- Name: payment_p2022_02_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_02_pkey;


--
-- TOC entry 5228 (class 0 OID 0)
-- Name: payment_p2022_03_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_03_pkey;


--
-- TOC entry 5229 (class 0 OID 0)
-- Name: payment_p2022_04_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_04_pkey;


--
-- TOC entry 5230 (class 0 OID 0)
-- Name: payment_p2022_05_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_05_pkey;


--
-- TOC entry 5231 (class 0 OID 0)
-- Name: payment_p2022_06_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_06_pkey;


--
-- TOC entry 5232 (class 0 OID 0)
-- Name: payment_p2022_07_pkey; Type: INDEX ATTACH; Schema: public; Owner: postgres
--

ALTER INDEX public.payment_pkey ATTACH PARTITION public.payment_p2022_07_pkey;


--
-- TOC entry 5287 (class 2620 OID 17212)
-- Name: film film_fulltext_trigger; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER film_fulltext_trigger BEFORE INSERT OR UPDATE ON public.film FOR EACH ROW EXECUTE FUNCTION tsvector_update_trigger('fulltext', 'pg_catalog.english', 'title', 'description');


--
-- TOC entry 5285 (class 2620 OID 17213)
-- Name: actor last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.actor FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5291 (class 2620 OID 17214)
-- Name: address last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.address FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5286 (class 2620 OID 17215)
-- Name: category last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.category FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5292 (class 2620 OID 17216)
-- Name: city last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.city FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5293 (class 2620 OID 17217)
-- Name: country last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.country FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5284 (class 2620 OID 17218)
-- Name: customer last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.customer FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5288 (class 2620 OID 17219)
-- Name: film last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.film FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5289 (class 2620 OID 17220)
-- Name: film_actor last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.film_actor FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5290 (class 2620 OID 17221)
-- Name: film_category last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.film_category FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5294 (class 2620 OID 17222)
-- Name: inventory last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.inventory FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5295 (class 2620 OID 17223)
-- Name: language last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.language FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5296 (class 2620 OID 17224)
-- Name: rental last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.rental FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5297 (class 2620 OID 17225)
-- Name: staff last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.staff FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5298 (class 2620 OID 17226)
-- Name: store last_updated; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER last_updated BEFORE UPDATE ON public.store FOR EACH ROW EXECUTE FUNCTION public.last_updated();


--
-- TOC entry 5281 (class 2606 OID 17439)
-- Name: fact_rental fk_fact_customer; Type: FK CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental
    ADD CONSTRAINT fk_fact_customer FOREIGN KEY (customer_id) REFERENCES dw.dim_customer(customer_id);


--
-- TOC entry 5282 (class 2606 OID 17444)
-- Name: fact_rental fk_fact_date; Type: FK CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental
    ADD CONSTRAINT fk_fact_date FOREIGN KEY (date_key) REFERENCES dw.dim_date(date_key);


--
-- TOC entry 5283 (class 2606 OID 17452)
-- Name: fact_rental fk_fact_film; Type: FK CONSTRAINT; Schema: dw; Owner: postgres
--

ALTER TABLE ONLY dw.fact_rental
    ADD CONSTRAINT fk_fact_film FOREIGN KEY (film_id) REFERENCES dw.dim_film(film_id);


--
-- TOC entry 5253 (class 2606 OID 17227)
-- Name: address address_city_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.address
    ADD CONSTRAINT address_city_id_fkey FOREIGN KEY (city_id) REFERENCES public.city(city_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5254 (class 2606 OID 17232)
-- Name: city city_country_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.city
    ADD CONSTRAINT city_country_id_fkey FOREIGN KEY (country_id) REFERENCES public.country(country_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5245 (class 2606 OID 17237)
-- Name: customer customer_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customer
    ADD CONSTRAINT customer_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.address(address_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5246 (class 2606 OID 17242)
-- Name: customer customer_store_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.customer
    ADD CONSTRAINT customer_store_id_fkey FOREIGN KEY (store_id) REFERENCES public.store(store_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5249 (class 2606 OID 17247)
-- Name: film_actor film_actor_actor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_actor
    ADD CONSTRAINT film_actor_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES public.actor(actor_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5250 (class 2606 OID 17252)
-- Name: film_actor film_actor_film_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_actor
    ADD CONSTRAINT film_actor_film_id_fkey FOREIGN KEY (film_id) REFERENCES public.film(film_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5251 (class 2606 OID 17257)
-- Name: film_category film_category_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_category
    ADD CONSTRAINT film_category_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.category(category_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5252 (class 2606 OID 17262)
-- Name: film_category film_category_film_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film_category
    ADD CONSTRAINT film_category_film_id_fkey FOREIGN KEY (film_id) REFERENCES public.film(film_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5247 (class 2606 OID 17267)
-- Name: film film_language_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film
    ADD CONSTRAINT film_language_id_fkey FOREIGN KEY (language_id) REFERENCES public.language(language_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5248 (class 2606 OID 17272)
-- Name: film film_original_language_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.film
    ADD CONSTRAINT film_original_language_id_fkey FOREIGN KEY (original_language_id) REFERENCES public.language(language_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5255 (class 2606 OID 17277)
-- Name: inventory inventory_film_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_film_id_fkey FOREIGN KEY (film_id) REFERENCES public.film(film_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5256 (class 2606 OID 17282)
-- Name: inventory inventory_store_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_store_id_fkey FOREIGN KEY (store_id) REFERENCES public.store(store_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5257 (class 2606 OID 17287)
-- Name: payment_p2022_01 payment_p2022_01_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_01
    ADD CONSTRAINT payment_p2022_01_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5258 (class 2606 OID 17292)
-- Name: payment_p2022_01 payment_p2022_01_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_01
    ADD CONSTRAINT payment_p2022_01_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5259 (class 2606 OID 17297)
-- Name: payment_p2022_01 payment_p2022_01_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_01
    ADD CONSTRAINT payment_p2022_01_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5260 (class 2606 OID 17302)
-- Name: payment_p2022_02 payment_p2022_02_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_02
    ADD CONSTRAINT payment_p2022_02_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5261 (class 2606 OID 17307)
-- Name: payment_p2022_02 payment_p2022_02_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_02
    ADD CONSTRAINT payment_p2022_02_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5262 (class 2606 OID 17312)
-- Name: payment_p2022_02 payment_p2022_02_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_02
    ADD CONSTRAINT payment_p2022_02_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5263 (class 2606 OID 17317)
-- Name: payment_p2022_03 payment_p2022_03_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_03
    ADD CONSTRAINT payment_p2022_03_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5264 (class 2606 OID 17322)
-- Name: payment_p2022_03 payment_p2022_03_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_03
    ADD CONSTRAINT payment_p2022_03_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5265 (class 2606 OID 17327)
-- Name: payment_p2022_03 payment_p2022_03_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_03
    ADD CONSTRAINT payment_p2022_03_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5266 (class 2606 OID 17332)
-- Name: payment_p2022_04 payment_p2022_04_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_04
    ADD CONSTRAINT payment_p2022_04_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5267 (class 2606 OID 17337)
-- Name: payment_p2022_04 payment_p2022_04_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_04
    ADD CONSTRAINT payment_p2022_04_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5268 (class 2606 OID 17342)
-- Name: payment_p2022_04 payment_p2022_04_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_04
    ADD CONSTRAINT payment_p2022_04_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5269 (class 2606 OID 17347)
-- Name: payment_p2022_05 payment_p2022_05_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_05
    ADD CONSTRAINT payment_p2022_05_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5270 (class 2606 OID 17352)
-- Name: payment_p2022_05 payment_p2022_05_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_05
    ADD CONSTRAINT payment_p2022_05_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5271 (class 2606 OID 17357)
-- Name: payment_p2022_05 payment_p2022_05_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_05
    ADD CONSTRAINT payment_p2022_05_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5272 (class 2606 OID 17362)
-- Name: payment_p2022_06 payment_p2022_06_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_06
    ADD CONSTRAINT payment_p2022_06_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id);


--
-- TOC entry 5273 (class 2606 OID 17367)
-- Name: payment_p2022_06 payment_p2022_06_rental_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_06
    ADD CONSTRAINT payment_p2022_06_rental_id_fkey FOREIGN KEY (rental_id) REFERENCES public.rental(rental_id);


--
-- TOC entry 5274 (class 2606 OID 17372)
-- Name: payment_p2022_06 payment_p2022_06_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.payment_p2022_06
    ADD CONSTRAINT payment_p2022_06_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id);


--
-- TOC entry 5275 (class 2606 OID 17377)
-- Name: rental rental_customer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rental
    ADD CONSTRAINT rental_customer_id_fkey FOREIGN KEY (customer_id) REFERENCES public.customer(customer_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5276 (class 2606 OID 17382)
-- Name: rental rental_inventory_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rental
    ADD CONSTRAINT rental_inventory_id_fkey FOREIGN KEY (inventory_id) REFERENCES public.inventory(inventory_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5277 (class 2606 OID 17387)
-- Name: rental rental_staff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rental
    ADD CONSTRAINT rental_staff_id_fkey FOREIGN KEY (staff_id) REFERENCES public.staff(staff_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5278 (class 2606 OID 17392)
-- Name: staff staff_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.staff
    ADD CONSTRAINT staff_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.address(address_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5279 (class 2606 OID 17397)
-- Name: staff staff_store_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.staff
    ADD CONSTRAINT staff_store_id_fkey FOREIGN KEY (store_id) REFERENCES public.store(store_id);


--
-- TOC entry 5280 (class 2606 OID 17402)
-- Name: store store_address_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.store
    ADD CONSTRAINT store_address_id_fkey FOREIGN KEY (address_id) REFERENCES public.address(address_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- TOC entry 5506 (class 0 OID 0)
-- Dependencies: 5
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: postgres
--

REVOKE USAGE ON SCHEMA public FROM PUBLIC;
GRANT ALL ON SCHEMA public TO PUBLIC;


--
-- TOC entry 5495 (class 0 OID 17463)
-- Dependencies: 268 5502
-- Name: mv_monthly_sales; Type: MATERIALIZED VIEW DATA; Schema: dw; Owner: postgres
--

REFRESH MATERIALIZED VIEW dw.mv_monthly_sales;


-- Completed on 2026-03-11 23:00:27

--
-- PostgreSQL database dump complete
--

\unrestrict b8U4I8mDD2WF2AuQYLJn2aeOmxlsK4xoC8qdDXJk5vSdpwWuKy76dKaCXbIdmvS

