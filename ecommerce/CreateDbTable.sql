-- ============================================
-- CREATE DATABASE (run separately in psql)
-- ============================================
-- CREATE DATABASE ecommerce;

-- ============================================
-- DROP EXISTING TABLES (for clean setup)
-- ============================================

DROP TABLE IF EXISTS public.sale_order_item CASCADE;
DROP TABLE IF EXISTS public.sale_order CASCADE;
DROP TABLE IF EXISTS public.member CASCADE;
DROP TABLE IF EXISTS public.member_role CASCADE;
DROP TABLE IF EXISTS public.product CASCADE;

-- ============================================
-- CREATE TABLES (Pre-existing schema)
-- ============================================

CREATE TABLE public.member_role (
    id SERIAL PRIMARY KEY,
    name CHARACTER VARYING(25)
);

CREATE TABLE public.member (
    id SERIAL PRIMARY KEY,
    username CHARACTER VARYING(50) NOT NULL UNIQUE,
    email CHARACTER VARYING(50) NOT NULL UNIQUE,
    dob DATE NOT NULL,
    password CHARACTER VARYING(255) NOT NULL,
    role INTEGER NOT NULL,
    gender CHARACTER(1) NOT NULL,
    CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id)
);

CREATE TABLE public.product (
    id SERIAL PRIMARY KEY,
    name CHARACTER VARYING(255),
    description TEXT,
    unit_price NUMERIC NOT NULL,
    stock_quantity NUMERIC DEFAULT 0 NOT NULL,
    country CHARACTER VARYING(100),
    product_type CHARACTER VARYING(50),
    image_url CHARACTER VARYING(255) DEFAULT '/images/product.png',
    manufactured_on TIMESTAMP WITHOUT TIME ZONE
);

CREATE TABLE public.sale_order (
    id SERIAL PRIMARY KEY,
    member_id INTEGER,
    order_datetime TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    status CHARACTER VARYING(10),
    CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id)
);

CREATE TABLE public.sale_order_item (
    id SERIAL PRIMARY KEY,
    sale_order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity NUMERIC NOT NULL,
    CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id),
    CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id)
);

CREATE TABLE public.review (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id integer NOT NULL REFERENCES public.member(id),
    product_id integer NOT NULL REFERENCES public.product(id),
    rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text text NOT NULL CHECK (btrim(review_text) <> ''),
    created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamptz,
    CONSTRAINT review_member_product_unique UNIQUE (member_id, product_id)
);

CREATE OR REPLACE FUNCTION public.create_review(
    p_member_id integer,
    p_product_id integer,
    p_rating integer,
    p_review_text text
)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_id integer;
BEGIN
    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR btrim(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.sale_order AS o
        JOIN public.sale_order_item AS i
            ON i.sale_order_id = o.id
        WHERE o.member_id = p_member_id
          AND i.product_id = p_product_id
          AND o.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from completed orders.';
    END IF;

    INSERT INTO public.review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, btrim(p_review_text))
    ON CONFLICT (member_id, product_id) DO NOTHING
    RETURNING id INTO v_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'You have already reviewed this product.';
    END IF;

    RETURN v_review_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_review(
    p_member_id integer,
    p_review_id integer,
    p_rating integer,
    p_review_text text
)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_id integer;
BEGIN
    IF p_rating IS NULL OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR btrim(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    UPDATE public.review AS r
    SET rating = p_rating,
        review_text = btrim(p_review_text),
        updated_at = CURRENT_TIMESTAMP
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found or does not belong to this member.';
    END IF;

    RETURN v_review_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_review(
    p_member_id integer,
    p_review_id integer
)
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_id integer;
BEGIN
    DELETE FROM public.review AS r
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found or does not belong to this member.';
    END IF;

    RETURN v_review_id;
END;
$$;
