--Приключение на 5 минут, вошли и вышли

--Подключаем шифрование
CREATE EXTENSION IF NOT EXISTS pgcrypto;
--ALTER SYSTEM SET password_encryption = 'scram-sha-256';
--SELECT pg_reload_conf();

--создание схем
CREATE SCHEMA IF NOT EXISTS app;
CREATE SCHEMA IF NOT EXISTS ref;
CREATE SCHEMA IF NOT EXISTS stg;
CREATE SCHEMA IF NOT EXISTS audit;
REVOKE ALL ON SCHEMA public FROM public;
REVOKE ALL ON SCHEMA app, ref, stg, audit FROM public;
GRANT USAGE ON SCHEMA public TO public;

--создание ролей и их составляющих. Не втупую, а чтобы не упало
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_reader') THEN CREATE ROLE app_reader NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_writer') THEN CREATE ROLE app_writer NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_owner') THEN CREATE ROLE app_owner NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'auditor') THEN CREATE ROLE auditor NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ddl_admin') THEN CREATE ROLE ddl_admin NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dml_admin') THEN CREATE ROLE dml_admin NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'security_admin') THEN CREATE ROLE security_admin NOLOGIN; END IF;
END
$$;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'reader') THEN CREATE ROLE reader LOGIN NOINHERIT PASSWORD 'qazwsx1!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'writer') THEN CREATE ROLE writer LOGIN NOINHERIT PASSWORD 'qazwsx2!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'owner') THEN CREATE ROLE owner LOGIN NOINHERIT PASSWORD 'qazwsx3!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'audi') THEN CREATE ROLE audi LOGIN NOINHERIT PASSWORD 'qazwsx4!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ddl_lord') THEN CREATE ROLE ddl_lord LOGIN NOINHERIT PASSWORD 'qazwsx5!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dml_lord') THEN CREATE ROLE dml_lord LOGIN NOINHERIT PASSWORD 'qazwsx6!'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'secure') THEN CREATE ROLE secure LOGIN NOINHERIT PASSWORD 'qazwsx7!'; END IF;
END
$$;

--передача свойств, добавление в группу, я еще кучу синонимов могу придумать (Выдача групповых ролей логин-ролям)
GRANT app_reader TO reader;
GRANT app_writer TO writer;
GRANT app_owner TO owner;
GRANT auditor TO audi;
GRANT ddl_admin TO ddl_lord;
GRANT dml_admin TO dml_lord;
GRANT security_admin TO secure;

-- Иерархия наследования прав (не анархия, ура)
GRANT app_reader TO app_writer;
GRANT app_writer TO app_owner;

--Усаги по ролям и схемам
GRANT USAGE ON SCHEMA app, ref, stg, audit TO security_admin;
ALTER ROLE security_admin WITH CREATEROLE;

GRANT CREATE ON SCHEMA ref, app, stg, audit TO app_owner;
GRANT USAGE ON SCHEMA ref, app, stg, audit TO app_owner;

GRANT USAGE ON SCHEMA ref TO app_reader, app_writer, app_owner, dml_admin, ddl_admin;
GRANT USAGE ON SCHEMA app TO app_reader, app_writer, app_owner, dml_admin, ddl_admin;
GRANT USAGE ON SCHEMA stg TO app_reader, app_writer, app_owner, auditor, ddl_admin, dml_admin, security_admin;
GRANT USAGE ON SCHEMA audit TO auditor, security_admin;
GRANT CREATE ON SCHEMA app, ref, stg TO ddl_admin;

--Все для владельца
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app REVOKE ALL ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref REVOKE ALL ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg REVOKE ALL ON FUNCTIONS FROM PUBLIC;

--для читателя только необходимое
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT SELECT ON TABLES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT USAGE, SELECT ON SEQUENCES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT ON TABLES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT USAGE, SELECT ON SEQUENCES TO app_reader;

--для писателя
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;

--для аудитора
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg GRANT SELECT ON TABLES TO auditor;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg GRANT SELECT ON SEQUENCES TO auditor;

-- для dml_admin
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA app GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO dml_admin;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA ref GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO dml_admin;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA stg GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO dml_admin;

--аналогично для ддл-а (??? Если судить по заданию, этот тоже умеет создавать таблицы. "Порвите и забудьте. Но запомните!")
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app REVOKE ALL ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref REVOKE ALL ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg REVOKE ALL ON FUNCTIONS FROM PUBLIC;

--от ддл к читателю
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app GRANT SELECT ON TABLES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app GRANT USAGE, SELECT ON SEQUENCES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref GRANT SELECT ON TABLES TO app_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref GRANT USAGE, SELECT ON SEQUENCES TO app_reader;

--к писцу
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA app GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA ref GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_writer;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_writer;

--к аудитору
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg GRANT SELECT ON TABLES TO auditor;
ALTER DEFAULT PRIVILEGES FOR ROLE ddl_admin IN SCHEMA stg GRANT SELECT ON SEQUENCES TO auditor;

--для секурити админа
ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit REVOKE ALL ON SEQUENCES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit REVOKE ALL ON FUNCTIONS FROM PUBLIC;
ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit GRANT SELECT ON TABLES TO auditor;
ALTER DEFAULT PRIVILEGES FOR ROLE security_admin IN SCHEMA audit GRANT SELECT ON SEQUENCES TO auditor;


-- Создаем от app_owner (он овнер, а не ддл)
SET ROLE app_owner;

--Создание таблиц
CREATE TABLE IF NOT EXISTS ref.region(
    region_id SERIAL PRIMARY KEY,
    name VARCHAR(25) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.department(
    department_id SERIAL PRIMARY KEY,
    region_id INTEGER NOT NULL REFERENCES ref.region(region_id) ON DELETE RESTRICT,
    name VARCHAR(150) NOT NULL,
    address TEXT,
    phone VARCHAR(15) UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.levelDopuska(
    levelDopuska_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.post(
    post_id SERIAL PRIMARY KEY,
    levelDopuska_id INTEGER NOT NULL REFERENCES ref.levelDopuska(levelDopuska_id) ON DELETE RESTRICT,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.zaivlenieStatus(
    zaivlenieStatus_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.checkoutStatus(
    checkoutStatus_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.caseStatus(
    caseStatus_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.typeOfExpertise(
    typeOfExpertise_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.typeEvidence(
    typeEvidence_id SERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS ref.segment (
    segment_id SERIAL PRIMARY KEY,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL, 
    org_type VARCHAR(40) NOT NULL CHECK (org_type IN ('ГУ МВД', 'УМВД', 'ОВД')),
    is_head BOOLEAN NOT NULL DEFAULT FALSE, 
    inn VARCHAR(12) UNIQUE,
    kpp VARCHAR(9), 
    ogrn VARCHAR(15) UNIQUE, 
    legal_address TEXT,
    actual_address TEXT,
    phone VARCHAR(20),
    email VARCHAR(100),
    head_full_name VARCHAR(150),
    head_position VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS app.passport(
    passport_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    series BYTEA NOT NULL,
    number BYTEA NOT NULL,
    date_of_issue DATE NOT NULL,
    issued_by VARCHAR(256) NOT NULL
);

CREATE TABLE IF NOT EXISTS app.register(
    register_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    last_name VARCHAR(50) NOT NULL,
    name VARCHAR(50) NOT NULL,
    middle_name VARCHAR(50),
    birthday DATE NOT NULL,
    passport_id INTEGER NOT NULL REFERENCES app.passport(passport_id) ON DELETE RESTRICT,
    registration_address VARCHAR(200) NOT NULL,
    residential_address VARCHAR(200) NOT NULL,
    gender VARCHAR(1) NOT NULL CHECK (gender IN ('М', 'Ж'))
);

CREATE TABLE IF NOT EXISTS app.employee(
    employee_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    last_name VARCHAR(50) NOT NULL,
    name VARCHAR(50) NOT NULL,
    middle_name VARCHAR(50),
    post_id INTEGER NOT NULL REFERENCES ref.post(post_id) ON DELETE RESTRICT,
    department_id INTEGER NOT NULL REFERENCES ref.department(department_id) ON DELETE RESTRICT,
    email VARCHAR(50) UNIQUE,
    phone VARCHAR(15) UNIQUE,
    date_of_employment DATE NOT NULL,
    date_of_unemployment DATE,
    birthday DATE NOT NULL,
    CONSTRAINT unemployment_after_employment CHECK (date_of_unemployment IS NULL OR date_of_unemployment >= date_of_employment),
    CONSTRAINT birthday_before_employment CHECK (birthday < date_of_employment),
    CONSTRAINT age_at_employment CHECK (birthday <= (date_of_employment - INTERVAL '18 years')::DATE)
);

CREATE TABLE IF NOT EXISTS app.zaivlenie(
    zaivlenie_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    register_id INTEGER NOT NULL REFERENCES app.register(register_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    filing_date DATE NOT NULL,
    content TEXT,
    registration_date DATE NOT NULL,
    zaivlenieStatus_id INTEGER NOT NULL REFERENCES ref.zaivlenieStatus(zaivlenieStatus_id) ON DELETE RESTRICT,
    is_extended BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT registration_after_filing CHECK (registration_date >= filing_date)
);

CREATE TABLE IF NOT EXISTS app.checkout(
    checkout_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    employee_id INTEGER NOT NULL REFERENCES app.employee(employee_id) ON DELETE RESTRICT,
    zaivlenie_id INTEGER NOT NULL REFERENCES app.zaivlenie(zaivlenie_id) ON DELETE RESTRICT,
    start_date DATE NOT NULL,
    end_date DATE,
    result TEXT,
    is_extended BOOLEAN NOT NULL DEFAULT FALSE,
    checkoutStatus_id INTEGER NOT NULL REFERENCES ref.checkoutStatus(checkoutStatus_id) ON DELETE RESTRICT,
    CONSTRAINT end_after_start CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE TABLE IF NOT EXISTS app.postanovlenie(
    postanovlenie_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    checkout_id INTEGER NOT NULL REFERENCES app.checkout(checkout_id) ON DELETE RESTRICT,
    employee_id INTEGER NOT NULL REFERENCES app.employee(employee_id) ON DELETE RESTRICT,
    date_issued DATE NOT NULL,
    type VARCHAR(60) NOT NULL CHECK (type IN ('О возбуждении дела', 'Об отказе возбуждения дела')),
    content TEXT
);

CREATE TABLE IF NOT EXISTS app.criminalCase(
    criminalCase_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    postanovlenie_id INTEGER NOT NULL REFERENCES app.postanovlenie(postanovlenie_id) ON DELETE RESTRICT,
    employee_id INTEGER NOT NULL REFERENCES app.employee(employee_id) ON DELETE RESTRICT,
    date_of_initiation DATE NOT NULL,
    closing_date DATE,
    caseStatus_id INTEGER NOT NULL REFERENCES ref.caseStatus(caseStatus_id) ON DELETE RESTRICT,
    date_of_the_crime DATE,
    place_of_the_crime TEXT,
    content TEXT,
    CONSTRAINT closing_after_initiation CHECK (closing_date IS NULL OR closing_date >= date_of_initiation),
    CONSTRAINT crime_before_initiation CHECK (date_of_the_crime IS NULL OR date_of_the_crime <= date_of_initiation)
);

CREATE TABLE IF NOT EXISTS app.crimCase_register(
    crimCase_register_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    criminalCase_id INTEGER NOT NULL REFERENCES app.criminalCase(criminalCase_id) ON DELETE RESTRICT,
    register_id INTEGER NOT NULL REFERENCES app.register(register_id) ON DELETE RESTRICT,
    person_role VARCHAR(128) NOT NULL CHECK (person_role IN ('Потерпевший', 'Потерпевшая', 'Подозреваемый', 'Свидетель', 'Заявитель')),
    testimony TEXT,
    CONSTRAINT crimCase_register_unique UNIQUE (criminalCase_id, register_id, person_role)
);

CREATE TABLE IF NOT EXISTS app.expertise(
    expertise_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    typeOfExpertise_id INTEGER NOT NULL REFERENCES ref.typeOfExpertise(typeOfExpertise_id) ON DELETE RESTRICT,
    employee_id INTEGER NOT NULL REFERENCES app.employee(employee_id) ON DELETE RESTRICT,
    start_date DATE NOT NULL,
    end_date DATE,
    result TEXT,
    CONSTRAINT end_after_start CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE TABLE IF NOT EXISTS app.evidence(
    evidence_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    number VARCHAR(15) NOT NULL UNIQUE,
    typeEvidence_id INTEGER NOT NULL REFERENCES ref.typeEvidence(typeEvidence_id) ON DELETE RESTRICT,
    location TEXT NOT NULL,
    content TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS app.evidence_expertise(
    evidence_expertise_id SERIAL PRIMARY KEY,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    evidence_id INTEGER NOT NULL REFERENCES app.evidence(evidence_id) ON DELETE RESTRICT,
    expertise_id INTEGER NOT NULL REFERENCES app.expertise(expertise_id) ON DELETE RESTRICT,
    CONSTRAINT evidence_expertise_unique UNIQUE (evidence_id, expertise_id)
);

--РАБОТА С ЛОГАМИ
CREATE TABLE IF NOT EXISTS audit.login_log(
    log_id SERIAL PRIMARY KEY,
    login_time TIMESTAMP DEFAULT now(),
    username TEXT NOT NULL,
    client_ip INET,
    session_role VARCHAR(50),
    application VARCHAR(100)
);
REVOKE ALL ON audit.login_log FROM PUBLIC;
CREATE OR REPLACE FUNCTION audit.log_connection()
    RETURNS event_trigger
    LANGUAGE plpgsql
    SECURITY DEFINER
    SET search_path = app, public
AS $$
BEGIN
    INSERT INTO audit.login_log(username, client_ip, session_role, application)
    VALUES (session_user, inet_client_addr(), current_user, current_setting('application_name', true));
END;
$$;
CREATE TABLE IF NOT EXISTS stg.raw_zaivlenie(
    raw_id SERIAL PRIMARY KEY,
    last_name VARCHAR(100),
    name VARCHAR(100),
    middle_name VARCHAR(100),
    birthday VARCHAR(20),
    passport_series VARCHAR(10),
    passport_number VARCHAR(10),
    filing_date VARCHAR(20),
    content TEXT,
    number VARCHAR(60),
    source_file VARCHAR(255),
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    row_num INTEGER,
    status VARCHAR(20) NOT NULL DEFAULT 'новый' CHECK (status IN ('новый', 'обработанный', 'ошибка', 'отвергнутый')),
    error_message TEXT
);

--индексы

CREATE INDEX idx_zaivlenie_register ON app.zaivlenie(register_id);
CREATE INDEX idx_checkout_employee  ON app.checkout(employee_id);
CREATE INDEX idx_checkout_zaivlenie ON app.checkout(zaivlenie_id);
CREATE INDEX idx_postanovlenie_checkout ON app.postanovlenie(checkout_id);
CREATE INDEX idx_criminalCase_postan ON app.criminalCase(postanovlenie_id);
CREATE INDEX idx_criminalCase_employee ON app.criminalCase(employee_id);
CREATE INDEX idx_crimCase_register_case ON app.crimCase_register(criminalCase_id);
CREATE INDEX idx_crimCase_register_reg ON app.crimCase_register(register_id);
CREATE INDEX idx_expertise_employee ON app.expertise(employee_id);
CREATE INDEX idx_evidence_expertise_ev ON app.evidence_expertise(evidence_id);
CREATE INDEX idx_evidence_expertise_exp ON app.evidence_expertise(expertise_id);
CREATE INDEX idx_raw_zaivlenie_status ON stg.raw_zaivlenie(status);

CREATE INDEX idx_employee_seg_dept ON app.employee(segment_id, department_id);
CREATE INDEX idx_employee_seg_post ON app.employee(segment_id, post_id);
CREATE INDEX idx_zaivlenie_seg_reg ON app.zaivlenie(segment_id, register_id);
CREATE INDEX idx_zaivlenie_seg_status ON app.zaivlenie(segment_id, zaivlenieStatus_id);
CREATE INDEX idx_checkout_seg_emp ON app.checkout(segment_id, employee_id);
CREATE INDEX idx_checkout_seg_zaiv ON app.checkout(segment_id, zaivlenie_id);
CREATE INDEX idx_postanovlenie_seg_chk ON app.postanovlenie(segment_id, checkout_id);
CREATE INDEX idx_criminalCase_seg_post ON app.criminalCase(segment_id, postanovlenie_id);
CREATE INDEX idx_crimCase_register_seg_case ON app.crimCase_register(segment_id, criminalCase_id);
CREATE INDEX idx_crimCase_register_seg_reg ON app.crimCase_register(segment_id, register_id);
CREATE INDEX idx_evidence_expertise_seg_ev ON app.evidence_expertise(segment_id, evidence_id);
CREATE INDEX idx_evidence_expertise_seg_exp ON app.evidence_expertise(segment_id, expertise_id);

CREATE INDEX idx_register_passport ON app.register(passport_id);
CREATE INDEX idx_employee_seg_active ON app.employee(segment_id, date_of_unemployment) WHERE date_of_unemployment IS NULL;
CREATE INDEX idx_employee_seg_email ON app.employee(segment_id, email);
CREATE INDEX idx_employee_seg_phone ON app.employee(segment_id, phone);
CREATE INDEX idx_zaivlenie_seg_regdate ON app.zaivlenie(segment_id, registration_date);
CREATE INDEX idx_zaivlenie_seg_status_regdate ON app.zaivlenie(segment_id, zaivlenieStatus_id, registration_date);
CREATE INDEX idx_checkout_seg_status ON app.checkout(segment_id, checkoutStatus_id);
CREATE INDEX idx_checkout_seg_startdate ON app.checkout(segment_id, start_date);
CREATE INDEX idx_postanovlenie_seg_type_date ON app.postanovlenie(segment_id, type, date_issued);
CREATE INDEX idx_postanovlenie_seg_employee ON app.postanovlenie(segment_id, employee_id);
CREATE INDEX idx_criminalCase_seg_status ON app.criminalCase(segment_id, caseStatus_id);
CREATE INDEX idx_criminalCase_seg_initdate ON app.criminalCase(segment_id, date_of_initiation);
CREATE INDEX idx_criminalCase_seg_employee ON app.criminalCase(segment_id, employee_id);
CREATE INDEX idx_crimCase_register_seg_role ON app.crimCase_register(segment_id, person_role);
CREATE INDEX idx_expertise_seg_type ON app.expertise(segment_id, typeOfExpertise_id);
CREATE INDEX idx_expertise_seg_employee ON app.expertise(segment_id, employee_id);
CREATE INDEX idx_expertise_seg_startdate ON app.expertise(segment_id, start_date);
CREATE INDEX idx_evidence_seg_type ON app.evidence(segment_id, typeEvidence_id);
CREATE INDEX idx_department_region ON ref.department(region_id);
CREATE INDEX idx_post_levelDopuska ON ref.post(levelDopuska_id);
CREATE INDEX idx_register_seg ON app.register(segment_id);
CREATE INDEX idx_passport_seg ON app.passport(segment_id);

--чувствительные данные
ALTER TABLE app.employee ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employee FORCE ROW LEVEL SECURITY;
ALTER TABLE app.passport ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.passport FORCE ROW LEVEL SECURITY;
ALTER TABLE app.register ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.register FORCE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie FORCE ROW LEVEL SECURITY;
ALTER TABLE app.checkout ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.checkout FORCE ROW LEVEL SECURITY;
ALTER TABLE app.postanovlenie ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.postanovlenie FORCE ROW LEVEL SECURITY;
ALTER TABLE app.criminalCase ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.criminalCase FORCE ROW LEVEL SECURITY;
ALTER TABLE app.crimCase_register ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.crimCase_register FORCE ROW LEVEL SECURITY;
ALTER TABLE app.expertise ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.expertise FORCE ROW LEVEL SECURITY;
ALTER TABLE app.evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.evidence FORCE ROW LEVEL SECURITY;
ALTER TABLE app.evidence_expertise ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.evidence_expertise FORCE ROW LEVEL SECURITY;

--комментарии
COMMENT ON TABLE ref.region IS 'Справочник районов города';
COMMENT ON TABLE ref.department IS 'Справочник отделов полиции';
COMMENT ON TABLE ref.levelDopuska IS 'Справочник уровней допуска сотрудников';
COMMENT ON TABLE ref.post IS 'Справочник должностей сотрудников';
COMMENT ON TABLE ref.zaivlenieStatus IS 'Справочник статусов заявлений';
COMMENT ON TABLE ref.checkoutStatus IS 'Справочник статусов проверок';
COMMENT ON TABLE ref.caseStatus IS 'Справочник стадий уголовных дел';
COMMENT ON TABLE ref.typeOfExpertise IS 'Справочник типов экспертиз';
COMMENT ON TABLE ref.typeEvidence IS 'Справочник типов улик';
COMMENT ON TABLE ref.segment IS 'Справочник организаций — ось изоляции данных';
COMMENT ON TABLE app.employee IS 'Таблица сотрудников содержит чувствительные данные';
COMMENT ON TABLE app.passport IS 'Таблица паспортных данных содержит чувствительные данные';
COMMENT ON TABLE app.register IS 'Регистр людей содержит чувствительные данные';
COMMENT ON TABLE app.zaivlenie IS 'Таблица заявлений содержит чувствительные данные';
COMMENT ON TABLE app.checkout IS 'Таблица проверок содержит чувствительные данные';
COMMENT ON TABLE app.postanovlenie IS 'Таблица постановлений содержит чувствительные данные';
COMMENT ON TABLE app.criminalCase IS 'Таблица уголовных дел содержит чувствительные данные';
COMMENT ON TABLE app.crimCase_register IS 'Связь уголовных дел и лиц содержит чувствительные данные';
COMMENT ON TABLE app.expertise IS 'Таблица экспертиз содержит чувствительные данные';
COMMENT ON TABLE app.evidence IS 'Таблица улик содержит чувствительные данные';
COMMENT ON TABLE app.evidence_expertise IS 'Связь улик и экспертиз содержит чувствительные данные';
COMMENT ON TABLE audit.login_log IS 'Журнал безопасности: логи подключений пользователей';
COMMENT ON TABLE stg.raw_zaivlenie IS 'Сырые данные заявлений из внешних источников';

GRANT SELECT ON ALL TABLES IN SCHEMA ref TO app_reader, app_writer, app_owner, dml_admin;
GRANT INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA ref TO app_writer, dml_admin, app_owner;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA ref TO app_writer, dml_admin, app_owner;

GRANT SELECT ON ALL TABLES IN SCHEMA app TO app_reader, app_writer, app_owner, dml_admin;
GRANT INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA app TO app_writer, app_owner, dml_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA app TO app_writer, app_owner, dml_admin;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA stg TO app_writer, app_owner, dml_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA stg TO app_writer, app_owner, dml_admin;
GRANT SELECT ON ALL TABLES IN SCHEMA stg TO auditor;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA stg TO auditor;

GRANT SELECT ON ALL TABLES IN SCHEMA audit TO auditor;
GRANT SELECT ON ALL SEQUENCES IN SCHEMA audit TO auditor;

RESET ROLE;

SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS ref.user_segment(
    user_name  TEXT NOT NULL,
    segment_id INTEGER NOT NULL REFERENCES ref.segment(segment_id) ON DELETE RESTRICT,
    PRIMARY KEY (user_name, segment_id)
);
REVOKE ALL ON ref.user_segment FROM PUBLIC;
GRANT SELECT ON ref.user_segment TO app_owner, security_admin;

CREATE OR REPLACE FUNCTION app.set_session_ctx(p_segment_id integer, p_actor_id text DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, ref
AS $$
DECLARE
    v_allowed_segment integer;
    v_role_name text;
BEGIN
    IF p_actor_id IS NULL THEN
        v_role_name := session_user;
    ELSE
        v_role_name := p_actor_id;
    END IF;
    SELECT us.segment_id
    INTO v_allowed_segment
    FROM ref.user_segment us
    WHERE us.user_name = v_role_name AND us.segment_id = p_segment_id;
    IF v_allowed_segment IS NULL THEN
        RAISE EXCEPTION 'Роль % не имеет права на сегмент %', v_role_name, p_segment_id;
    END IF;
    PERFORM set_config('app.segment_id', p_segment_id::text, true);
END;
$$;

REVOKE ALL ON FUNCTION app.set_session_ctx(integer, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.set_session_ctx(integer, text) TO app_reader, app_writer, app_owner, dml_admin;

CREATE OR REPLACE FUNCTION app.current_segment_id()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, ref
AS $$
    SELECT us.segment_id
    FROM ref.user_segment us
    WHERE us.user_name = session_user
      AND (
            NULLIF(current_setting('app.segment_id', true), '') IS NULL
            OR (
                 NULLIF(current_setting('app.segment_id', true), '') ~ '^\d+$'
                 AND NULLIF(current_setting('app.segment_id', true), '')::int = us.segment_id
               )
          )
    LIMIT 1;
$$;

REVOKE ALL ON FUNCTION app.current_segment_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.current_segment_id() TO app_reader, app_writer, app_owner, dml_admin;

-- Паспорт
CREATE POLICY passport_select ON app.passport
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY passport_insert ON app.passport
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY passport_update ON app.passport
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY passport_delete ON app.passport
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Люди
CREATE POLICY register_select ON app.register
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY register_insert ON app.register
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY register_update ON app.register
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY register_delete ON app.register
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Сотрудники
CREATE POLICY employee_select ON app.employee
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY employee_insert ON app.employee
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY employee_update ON app.employee
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY employee_delete ON app.employee
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Заявление
CREATE POLICY zaivlenie_select ON app.zaivlenie
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY zaivlenie_insert ON app.zaivlenie
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY zaivlenie_update ON app.zaivlenie
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY zaivlenie_delete ON app.zaivlenie
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Проверка
CREATE POLICY checkout_select ON app.checkout
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY checkout_insert ON app.checkout
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY checkout_update ON app.checkout
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY checkout_delete ON app.checkout
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Постановление
CREATE POLICY postanovlenie_select ON app.postanovlenie
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY postanovlenie_insert ON app.postanovlenie
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY postanovlenie_update ON app.postanovlenie
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY postanovlenie_delete ON app.postanovlenie
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Уголовное дело
CREATE POLICY criminalCase_select ON app.criminalCase
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY criminalCase_insert ON app.criminalCase
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY criminalCase_update ON app.criminalCase
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY criminalCase_delete ON app.criminalCase
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Связь дела с людьми
CREATE POLICY crimCase_register_select ON app.crimCase_register
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY crimCase_register_insert ON app.crimCase_register
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY crimCase_register_update ON app.crimCase_register
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY crimCase_register_delete ON app.crimCase_register
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Экспертиза
CREATE POLICY expertise_select ON app.expertise
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY expertise_insert ON app.expertise
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY expertise_update ON app.expertise
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY expertise_delete ON app.expertise
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Улики
CREATE POLICY evidence_select ON app.evidence
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY evidence_insert ON app.evidence
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY evidence_update ON app.evidence
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY evidence_delete ON app.evidence
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

-- Связь улик с экспертизой
CREATE POLICY evidence_expertise_select ON app.evidence_expertise
    FOR SELECT TO app_reader, app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());
CREATE POLICY evidence_expertise_insert ON app.evidence_expertise
    FOR INSERT TO app_writer, app_owner, dml_admin
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY evidence_expertise_update ON app.evidence_expertise
    FOR UPDATE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id())
    WITH CHECK (segment_id = app.current_segment_id());
CREATE POLICY evidence_expertise_delete ON app.evidence_expertise
    FOR DELETE TO app_writer, app_owner, dml_admin
    USING (segment_id = app.current_segment_id());

RESET ROLE;

--вставки данных
INSERT INTO ref.region(name) VALUES
('Дзержинский'),
('Железнодорожный'),
('Заельцовский'),
('Калининский'),
('Кировский'),
('Ленинский'),
('Октябрьский'),
('Первомайский'),
('Советский'),
('Центральный');

INSERT INTO ref.department(region_id, name, address, phone) VALUES
(1,'Отдел полиции №5 «Дзержинский»', '630051, г. Новосибирск, пр. Дзержинского, 36','83832321461'),
(2,'Отдел полиции №2 «Железнодорожный»', '630004, г. Новосибирск, ул. Челюскинцев, 2','83832322089'),
(3,'Отдел полиции №3 «Заельцовский»', '630123, г. Новосибирск, Мочищенское шоссе, 18', '83832321057'),
(4,'Отдел полиции №4 «Калининский»','630110, г. Новосибирск, ул. Учительская, 40а','83832321986'),
(5, 'Отдел полиции №8 «Кировский»','630088, г. Новосибирск, ул. Петухова, 57','83832321592'),
(6,'Отдел полиции №7 «Ленинский»', '630054, г. Новосибирск, ул. Костычева, 6-а','83832321696'),
(7,'Отдел полиции №6 «Октябрьский»','630009, г. Новосибирск, ул. Грибоедова, 37', '83832321763'),
(8,'Отдел полиции №9 «Первомайский»','630030, г. Новосибирск, ул. Первомайская, 210','83832321593'),
(9,'Отдел полиции №10 «Советский»', '630055, г. Новосибирск, ул. Кутателадзе, 1', '83833320854'),
(10,'Отдел полиции №1 «Центральный»','630091, г. Новосибирск, ул. Мичурина, 27', '83832322176');

INSERT INTO ref.levelDopuska(name) VALUES
('Особой важности'),
('Совершенно секретно'),
('Секретно');

INSERT INTO ref.post(levelDopuska_id, name) VALUES
(1, 'Начальник отдела полиции'),
(2, 'Заместитель начальника отдела'),
(3, 'Начальник отдела участковых'),
(3, 'Старший оперуполномоченный'),
(3, 'Оперуполномоченный'),
(3, 'Следователь'),
(3, 'Старший следователь'),
(3, 'Дознаватель'),
(3, 'Эксперт-криминалист'),
(3, 'Участковый уполномоченный');

INSERT INTO ref.zaivlenieStatus(name) VALUES
('Зарегистрировано'),
('На рассмотрении'),
('Удовлетворено'),
('Отказано'),
('Отозвано'),
('Передано по подследственности'),
('Приостановлено'),
('Возобновлено'),
('Направлено в суд'),
('Архивировано');

INSERT INTO ref.checkoutStatus(name) VALUES
('Назначена'),
('В работе'),
('Приостановлена'),
('Завершена'),
('Продлена'),
('Отменена'),
('Передана в другой отдел'),
('Возобновлена'),
('Закрыта');

INSERT INTO ref.caseStatus(name) VALUES
('Возбуждено'),
('Расследуется'),
('Приостановлено'),
('Направлено прокурору'),
('Передано в суд'),
('Прекращено'),
('Приостановлено по розыску'),
('Соединено с другим делом'),
('Возобновлено'),
('Архивировано');

INSERT INTO ref.typeOfExpertise(name) VALUES
('Дактилоскопическая'),
('Трасологическая'),
('Баллистическая'),
('Почерковедческая'),
('Техническая экспертиза документов'),
('Судебно-медицинская'),
('Биологическая'),
('Химическая'),
('Психиатрическая'),
('Компьютерно-техническая');

INSERT INTO ref.typeEvidence(name) VALUES
('Оружие'),
('Боеприпасы'),
('Наркотические средства'),
('Документы'),
('Деньги'),
('Отпечатки пальцев'),
('Следы обуви'),
('Транспортное средство'),
('Электронный носитель'),
('Биологические образцы');

INSERT INTO ref.segment (code, name, org_type, is_head, inn, kpp, ogrn) VALUES
('GU-MVD-NSO',
 'Главное управление Министерства внутренних дел Российской Федерации по Новосибирской области',
 'ГУ МВД',
 TRUE,
 '5406012345',
 '540601001',
 '1025400000123');

INSERT INTO ref.user_segment(user_name, segment_id) VALUES
('writer', 1),
('owner', 1),
('audi', 1),
('reader', 1)
ON CONFLICT (user_name, segment_id) DO NOTHING;

SET app.crypto_key = 'strong-secret-key-for-lab-2026';

INSERT INTO app.passport(segment_id, series, number, date_of_issue, issued_by) VALUES
(1, pgp_sym_encrypt('5001', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('123456', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-03-12', 'ОУФМС России по Новосибирской области в Центральном районе'),
(1, pgp_sym_encrypt('5002', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('234567', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-07-21', 'ОУФМС России по Новосибирской области в Ленинском районе'),
(1, pgp_sym_encrypt('5003', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('345678', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-11-05', 'ОУФМС России по Новосибирской области в Кировском районе'),
(1, pgp_sym_encrypt('5004', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('456789', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-02-18', 'ОУФМС России по Новосибирской области в Дзержинском районе'),
(1, pgp_sym_encrypt('5005', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('567890', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-09-30', 'ОУФМС России по Новосибирской области в Заельцовском районе'),
(1, pgp_sym_encrypt('5006', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('678901', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-06-14', 'ОУФМС России по Новосибирской области в Октябрьском районе'),
(1, pgp_sym_encrypt('5007', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('789012', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-01-25', 'ОУФМС России по Новосибирской области в Калининском районе'),
(1, pgp_sym_encrypt('5008', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('890123', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-08-08', 'ОУФМС России по Новосибирской области в Советском районе'),
(1, pgp_sym_encrypt('5009', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('901234', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-12-03', 'ОУФМС России по Новосибирской области в Первомайском районе'),
(1, pgp_sym_encrypt('5010', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('012345', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-04-17', 'ОУФМС России по Новосибирской области в Железнодорожном районе'),
(1, pgp_sym_encrypt('5011', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('112233', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-10-29', 'ОУФМС России по Новосибирской области в Центральном районе'),
(1, pgp_sym_encrypt('5012', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('445566', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-05-11', 'ОУФМС России по Новосибирской области в Ленинском районе'),
(1, pgp_sym_encrypt('5013', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 pgp_sym_encrypt('556677', current_setting('app.crypto_key'), 'compress-algo=1, cipher-algo=aes256'),
 '2026-08-01', 'ОУФМС России по Новосибирской области в Октябрьском районе');

RESET app.crypto_key;

INSERT INTO app.register(segment_id, last_name, name, middle_name, birthday, passport_id, registration_address, residential_address, gender) VALUES
(1, 'Иванов', 'Иван', 'Иванович', '1985-04-12', 1, 'г. Новосибирск, ул. Ленина, 10, кв. 5', 'г. Новосибирск, ул. Ленина, 10, кв. 5','М'),
(1, 'Петрова', 'Анна', 'Сергеевна', '1990-08-23', 2, 'г. Новосибирск, ул. Кирова, 25, кв. 12','г. Новосибирск, ул. Ватутина, 8, кв. 3','Ж'),
(1, 'Сидоров', 'Дмитрий','Алексеевич', '1978-12-01', 3, 'г. Новосибирск, ул. Петухова, 50, кв. 7','г. Новосибирск, ул. Петухова, 50, кв. 7','М'),
(1, 'Кузнецова','Елена', 'Владимировна', '1995-03-17', 4, 'г. Новосибирск, пр. Дзержинского, 15, кв. 22','г. Новосибирск, ул. Авиастроителей, 3, кв. 9','Ж'),
(1, 'Смирнов', 'Алексей','Петрович', '1982-06-30', 5, 'г. Новосибирск, ул. Дуси Ковальчук, 100, кв. 4','г. Новосибирск, ул. Дуси Ковальчук, 100, кв. 4', 'М'),
(1, 'Волкова', 'Мария', 'Николаевна', '1988-11-11', 6,'г. Новосибирск, ул. Грибоедова, 20, кв. 8','г. Новосибирск, ул. Никитина, 5, кв. 2', 'Ж'),
(1, 'Морозов', 'Сергей', 'Андреевич', '1975-01-05', 7, 'г. Новосибирск, ул. Учительская, 30, кв. 15', 'г. Новосибирск, ул. Учительская, 30, кв. 15','М'),
(1, 'Новикова', 'Ольга', 'Дмитриевна', '1992-09-09', 8, 'г. Новосибирск, ул. Кутателадзе, 12, кв. 3', 'г. Новосибирск, пр. Академика Лаврентьева, 6, кв. 11','Ж'),
(1, 'Федоров', 'Николай','Игоревич', '1980-02-14', 9, 'г. Новосибирск, ул. Первомайская, 150, кв. 6', 'г. Новосибирск, ул. Первомайская, 150, кв. 6', 'М'),
(1, 'Соколова', 'Татьяна','Александровна', '1987-07-07', 10, 'г. Новосибирск, ул. Челюскинцев, 10, кв. 1', 'г. Новосибирск, ул. Ленина, 20, кв. 14', 'Ж'),
(1, 'Лебедев', 'Максим', 'Олегович', '1993-05-19', 11, 'г. Новосибирск, ул. Мичурина, 15, кв. 9', 'г. Новосибирск, ул. Мичурина, 15, кв. 9', 'М'),
(1, 'Козлова', 'Наталья','Викторовна', '1983-10-25', 12, 'г. Новосибирск, ул. Костычева, 20, кв. 4','г. Новосибирск, ул. Костычева, 20, кв. 4', 'Ж');

INSERT INTO app.employee (segment_id, last_name, name, middle_name, post_id, department_id, email, phone, date_of_employment, date_of_unemployment, birthday) VALUES
(1, 'Захаров','Алексей', 'Юрьевич', 1, 10, 'zaharov@mvd.ru','83832328209', '2010-05-12', NULL, '1975-03-20'),
(1, 'Симахин','Андрей', 'Владимирович', 1, 10, 'simahin@mvd.ru','83832322176', '2012-08-01', NULL, '1980-07-15'),
(1, 'Анохин', 'Николай', 'Владимирович', 1, 3,  'anohin@mvd.ru', '83832321057', '2015-02-10', NULL, '1983-11-02'),
(1, 'Квятковский', 'Юрий','Игоревич', 1, 4,  'kvyatkovsky@mvd.ru', '83832321986', '2011-09-20', NULL, '1978-06-28'),
(1, 'Михель', 'Виктор','Викторович', 1, 5,  'mihel@mvd.ru','83832321592', '2008-04-05', NULL, '1972-01-10'),
(1, 'Кренёв','Евгений','Борисович', 2, 6,  'krenev@mvd.ru', '83832321696', '2014-11-15', NULL, '1982-09-22'),
(1, 'Иванов','Евгений','Сергеевич', 3, 7,  'ivanov_e@mvd.ru', '83832321763', '2016-03-01', NULL, '1985-12-05'),
(1, 'Мышатин','Сергей', 'Владимирович', 1, 1,  'myshatin@mvd.ru', '83832321461', '2009-07-12', NULL, '1976-04-18'),
(1, 'Землюков','Илья', 'Сергеевич', 4, 1,  'zemlyukov@mvd.ru', '83832321504', '2018-01-20', NULL, '1990-08-30'),
(1, 'Солодовский','Александр','Сергеевич',2, 6,  'solodovsky@mvd.ru', '83832321697', '2013-06-10', NULL, '1981-05-14');

INSERT INTO app.zaivlenie (segment_id, register_id, number, filing_date, content, registration_date, zaivlenieStatus_id, is_extended) VALUES
(1, 1,  '12345', '2026-01-10', 'Кража из квартиры', '2026-01-10', 3, FALSE),
(1, 2,  '12346', '2026-01-15', 'Угроза физической расправы','2026-01-15', 3, FALSE),
(1, 3,  '12347', '2026-02-01', 'Мошенничество с банковской картой', '2026-02-01', 2, TRUE),
(1, 4,  '12348', '2026-02-10', 'ДТП с пострадавшим','2026-02-10', 4, FALSE),
(1, 5,  '12349', '2026-02-20', 'Пропажа человека', '2026-02-20', 3, FALSE),
(1, 6,  '12350', '2026-03-05', 'Разбойное нападение', '2026-03-05', 3, FALSE),
(1, 7,  '12351', '2026-03-12', 'Незаконная торговля','2026-03-12', 3, TRUE),
(1, 8,  '12352', '2026-03-20', 'Хищение имущества','2026-03-20', 3, FALSE),
(1, 9,  '12353', '2026-04-01', 'Нанесение телесных повреждений','2026-04-01', 3, FALSE),
(1, 10, '12354', '2026-04-05', 'Поджог автомобиля','2026-04-05', 4, FALSE),
(1, 11, '12355', '2026-04-10', 'Грабеж на улице', '2026-04-10', 3, FALSE),
(1, 12, '12356', '2026-04-15', 'Угон транспортного средства', '2026-04-15', 3, FALSE);

INSERT INTO app.checkout(segment_id, number, employee_id, zaivlenie_id, start_date, end_date, result, is_extended, checkoutStatus_id) VALUES
(1, 'КУСП-12345/2026', 9, 1, '2026-01-11', '2026-01-25', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12346/2026', 10, 2, '2026-01-16', '2026-01-30', 'Составлен протокол', FALSE, 4),
(1, 'КУСП-12347/2026', 6, 3, '2026-02-02', '2026-02-28', 'Требуется дополнительная проверка',TRUE,  5),
(1, 'КУСП-12348/2026', 7, 4, '2026-02-11', '2026-02-20', 'Отказано в возбуждении', FALSE, 4),
(1, 'КУСП-12349/2026', 8, 5, '2026-02-21', '2026-03-14', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12350/2026', 9, 6, '2026-03-06', '2026-03-24', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12351/2026', 10, 7, '2026-03-13', '2026-04-01', 'Материалы направлены в прокуратуру', TRUE,  4),
(1, 'КУСП-12352/2026', 6, 8, '2026-03-21', '2026-04-05', 'Собраны доказательства', FALSE, 4),
(1, 'КУСП-12353/2026', 7, 9, '2026-04-02', '2026-04-09', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12354/2026', 8, 10, '2026-04-06', '2026-04-11', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12355/2026', 9, 11, '2026-04-11', '2026-04-20', 'Материалы переданы в следствие', FALSE, 4),
(1, 'КУСП-12356/2026', 7, 12, '2026-04-16', '2026-04-25', 'Материалы переданы в следствие',  FALSE, 4);

INSERT INTO app.postanovlenie(segment_id, number, checkout_id, employee_id, date_issued, type, content) VALUES
(1, '541013826000125', 1,  9, '2026-01-26', 'О возбуждении дела', 'По факту кражи возбуждено уголовное дело'),
(1, '541013826000126', 2,  10, '2026-01-31', 'О возбуждении дела',  'По факту угрозы возбуждено уголовное дело'),
(1, '541013826000127', 3,  6, '2026-03-01', 'Об отказе возбуждения дела', 'Недостаточно доказательств'),
(1, '541013826000128', 4,  7, '2026-02-21', 'Об отказе возбуждения дела', 'Отсутствие состава преступления'),
(1, '541013826000129', 5,  8, '2026-03-15', 'О возбуждении дела','По факту пропажи человека возбуждено дело'),
(1, '541013826000130', 6,  9, '2026-03-25', 'О возбуждении дела','По факту разбоя возбуждено дело'),
(1, '541013826000131', 7,  10, '2026-04-02', 'О возбуждении дела', 'По факту незаконной торговли возбуждено дело'),
(1, '541013826000132', 8,  6, '2026-04-06', 'О возбуждении дела','По факту хищения возбуждено дело'),
(1, '541013826000133', 9,  7, '2026-04-10', 'О возбуждении дела',  'По факту нанесения телесных повреждений возбуждено дело'),
(1, '541013826000134', 10, 8, '2026-04-12', 'Об отказе возбуждения дела', 'Отсутствуют достаточные основания'),
(1, '541013826000137', 11, 9, '2026-04-21', 'О возбуждении дела', 'По факту грабежа возбуждено уголовное дело'),
(1, '541013826000138', 12, 7, '2026-04-26', 'О возбуждении дела', 'По факту угона транспортного средства возбуждено уголовное дело');

INSERT INTO app.criminalCase(segment_id, number, postanovlenie_id, employee_id, date_of_initiation, closing_date, caseStatus_id, date_of_the_crime, place_of_the_crime, content) VALUES
(1, '01-0621/2026', 1,  9, '2026-01-26', NULL, 2, '2026-01-09', 'г. Новосибирск, ул. Ленина, 10, кв. 5', 'Кража имущества из квартиры'),
(1, '01-0622/2026', 2,  10, '2026-01-31', NULL, 2, '2026-01-14', 'г. Новосибирск, ул. Кирова, 25', 'Угроза убийством'),
(1, '01-0623/2026', 7,  10, '2026-04-02', NULL, 2, '2026-03-10', 'г. Новосибирск, рынок «Гусинобродский»', 'Незаконная торговля'),
(1, '01-0624/2026', 8,  6, '2026-04-06', NULL, 3, '2026-03-19', 'г. Новосибирск, ул. Петухова, 50', 'Хищение имущества'),
(1, '01-0625/2026', 5,  8, '2026-03-15', NULL, 2, '2026-02-18', 'г. Новосибирск, ул. Первомайская, 150', 'Безвестное исчезновение'),
(1, '01-0626/2026', 6,  9, '2026-03-25', NULL, 4, '2026-03-04', 'г. Новосибирск, ул. Грибоедова, 37',  'Разбойное нападение'),
(1, '01-0627/2026', 9,  7, '2026-04-10', NULL, 2, '2026-03-30', 'г. Новосибирск, ул. Дуси Ковальчук, 100, кв. 4', 'Нанесение телесных повреждений'),
(1, '01-0628/2026', 10, 8, '2026-04-12', NULL, 1, '2026-04-04', 'г. Новосибирск, ул. Первомайская, 150, кв. 6','Поджог автомобиля'),
(1, '01-0629/2026', 11, 9, '2026-04-21', NULL, 2, '2026-04-09', 'г. Новосибирск, ул. Мичурина, 15', 'Грабеж на улице'),
(1, '01-0630/2026', 12, 7, '2026-04-26', NULL, 2, '2026-04-14', 'г. Новосибирск, ул. Костычева, 20',  'Угон транспортного средства');

INSERT INTO app.crimCase_register(segment_id, criminalCase_id, register_id, person_role, testimony) VALUES
(1, 1, 1, 'Потерпевший', 'Обнаружил пропажу имущества утром'),
(1, 1, 3, 'Подозреваемый', 'Отрицает причастность'),
(1, 2, 2, 'Потерпевшая', 'Получала угрозы по телефону'),
(1, 2, 5, 'Свидетель', 'Слышал конфликт между сторонами'),
(1, 3, 7, 'Подозреваемый', 'Задержан на месте торговли'),
(1, 3, 11, 'Свидетель', 'Покупал товар у подозреваемого'),
(1, 4, 4, 'Потерпевшая', 'Обнаружила пропажу после возвращения домой'),
(1, 5, 9, 'Заявитель', 'Сообщил о пропаже родственника'),
(1, 6, 6, 'Потерпевшая', 'Подверглась нападению вечером'),
(1, 6, 8, 'Свидетель', 'Видел человека, похожего на подозреваемого'),
(1, 7, 5, 'Потерпевший', 'Телесные повреждения получены в ходе конфликта'),
(1, 7, 12, 'Свидетель', 'Наблюдал конфликт со стороны'),
(1, 8, 10, 'Потерпевшая', 'Автомобиль сгорел ночью во дворе'),
(1, 8, 12, 'Свидетель', 'Видел человека, убегавшего от машины'),
(1, 9, 11, 'Потерпевший', 'Грабитель выхватил сумку на улице'),
(1, 9, 12, 'Свидетель', 'Видел убегавшего мужчину с сумкой'),
(1, 10, 12, 'Потерпевшая', 'Обнаружила пропажу автомобиля со стоянки'),
(1, 10, 11, 'Свидетель', 'Слышал звук разбитого стекла ночью');

INSERT INTO app.expertise(segment_id, number, typeOfExpertise_id, employee_id, start_date, end_date, result) VALUES
(1, '124-Д/2026',  1,  9,  '2026-01-27', '2026-02-05', 'Обнаружены отпечатки, совпадающие с подозреваемым'),
(1, '125-П/2026',  4,  10, '2026-02-01', '2026-02-10', 'Почерк на документе принадлежит заявителю'),
(1, '126-М/2026',  6,  6,  '2026-04-07', '2026-04-15', 'Причина смерти — механическая асфиксия'),
(1, '127-Б/2026',  3,  7,  '2026-03-26', '2026-04-05', 'Пуля выпущена из пистолета Макарова'),
(1, '128-Т/2026',  2,  8,  '2026-03-16', '2026-03-25', 'След обуви оставлен кроссовками 42 размера'),
(1, '129-КТ/2026', 10, 9,  '2026-04-03', '2026-04-12', 'На жестком диске обнаружены удаленные файлы'),
(1, '130-Био/2026', 7, 10, '2026-02-15', '2026-02-25', 'Биологический образец совпадает с образцом потерпевшей'),
(1, '131-ТЭД/2026', 5,  6,  '2026-03-27', '2026-04-08', 'Документ содержит признаки подделки'),
(1, '132-Д/2026', 1, 9,  '2026-04-11', '2026-04-20', 'Отпечатки пальцев на осколке стекла совпадают с подозреваемым'),
(1, '133-Х/2026', 8, 10, '2026-04-13', '2026-04-22', 'Обнаружены следы горючей смеси'),
(1, '134-Пси/2026', 9,  6,  '2026-03-02', '2026-03-10', 'Психическое состояние заявителя в норме'),
(1, '135-П/2026', 4,  7,  '2026-02-02', '2026-02-12', 'Подпись на документе выполнена потерпевшим');

INSERT INTO app.evidence(segment_id, number, typeEvidence_id, location, content) VALUES
(1, 'ВД-00001/2026', 6,  'г. Новосибирск, ул. Ленина, 10, кв. 5','Отпечатки пальцев на дверной ручке'),
(1, 'ВД-00002/2026', 4,  'г. Новосибирск, ул. Кирова, 25',  'Записка с угрозами'),
(1, 'ВД-00003/2026', 3,  'г. Новосибирск, рынок «Гусинобродский»', 'Пакет с порошкообразным веществом'),
(1, 'ВД-00004/2026', 7,  'г. Новосибирск, ул. Грибоедова, 37',  'След обуви у входа'),
(1, 'ВД-00005/2026', 1,  'г. Новосибирск, ул. Петухова, 50','Пистолет травматический'),
(1, 'ВД-00006/2026', 9,  'г. Новосибирск, ул. Первомайская, 150',  'Ноутбук потерпевшего'),
(1, 'ВД-00007/2026', 10, 'г. Новосибирск, ул. Грибоедова, 37', 'Образец крови с места происшествия'),
(1, 'ВД-00008/2026', 5,  'г. Новосибирск, ул. Петухова, 50',   'Денежные купюры с повреждениями'),
(1, 'ВД-00009/2026', 6,  'г. Новосибирск, ул. Дуси Ковальчук, 100, кв. 4', 'Отпечатки пальцев на стеклянной бутылке'),
(1, 'ВД-00010/2026', 9,  'г. Новосибирск, ул. Первомайская, 150, кв. 6','Мобильный телефон потерпевшего'),
(1, 'ВД-00011/2026', 4,  'г. Новосибирск, ул. Первомайская, 150', 'Записка с требованием выкупа'),
(1, 'ВД-00012/2026', 8,  'г. Новосибирск, ул. Ленина, 10', 'Автомобиль с повреждениями');

INSERT INTO app.evidence_expertise(segment_id, evidence_id, expertise_id) VALUES
(1, 1, 1),
(1, 2, 4),
(1, 3, 8),
(1, 4, 2),
(1, 5, 3),
(1, 6, 10),
(1, 7, 7),
(1, 8, 5),
(1, 9, 1),
(1, 10, 10),
(1, 11, 4),
(1, 12, 2);

RESET ROLE;


GRANT USAGE ON SCHEMA app TO auditor, app_writer;
GRANT SELECT ON ALL TABLES IN SCHEMA app TO auditor, app_writer;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA app TO auditor, app_writer;

DROP POLICY IF EXISTS auditor_sees_all_passport ON app.passport;
CREATE POLICY auditor_sees_all_passport
  ON app.passport
  FOR SELECT
  TO auditor
  USING (true);

DROP POLICY IF EXISTS auditor_sees_all_criminalCase ON app.criminalCase;
CREATE POLICY auditor_sees_all_criminalCase
  ON app.criminalCase
  FOR SELECT
  TO auditor
  USING (true);

DROP POLICY IF EXISTS writer_segment_filter_passport ON app.passport;
CREATE POLICY writer_segment_filter_passport
  ON app.passport
  FOR ALL
  TO app_writer
  USING (segment_id::text = current_setting('app.segment_id', true))
  WITH CHECK (segment_id::text = current_setting('app.segment_id', true));

DROP POLICY IF EXISTS writer_segment_filter_criminalCase ON app.criminalCase;
CREATE POLICY writer_segment_filter_criminalCase
  ON app.criminalCase
  FOR ALL
  TO app_writer
  USING (segment_id::text = current_setting('app.segment_id', true))
  WITH CHECK (segment_id::text = current_setting('app.segment_id', true));


CREATE SCHEMA IF NOT EXISTS test;

--CHECK 
CREATE TABLE IF NOT EXISTS test.checkout_check (
    checkout_id SERIAL PRIMARY KEY,
    employee_id INTEGER NOT NULL,
    zaivlenie_id INTEGER NOT NULL,
    zaivleniestatus_id INTEGER NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_extended BOOLEAN,
    CONSTRAINT status_check CHECK (zaivleniestatus_id != 4 AND zaivleniestatus_id != 5),
    CONSTRAINT date_check CHECK (start_date <= end_date),
    CONSTRAINT extended_check CHECK (is_extended = FALSE)
);

--Триггер
CREATE TABLE IF NOT EXISTS test.checkout_trigger (
    checkout_id SERIAL PRIMARY KEY,
    employee_id INTEGER NOT NULL,
    zaivlenie_id INTEGER NOT NULL,
    zaivleniestatus_id INTEGER NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_extended BOOLEAN
);

CREATE OR REPLACE FUNCTION "Проверка корректных данных"()
RETURNS trigger
LANGUAGE plpgsql
AS $BODY$
BEGIN
    IF (NEW.zaivleniestatus_id = 4 OR NEW.zaivleniestatus_id = 5) THEN
        RAISE EXCEPTION 'На данный статус заявления нельзя создать проверку';
    END IF;
    IF (NEW.start_date > NEW.end_date) THEN
        RAISE EXCEPTION 'Дата начала пощ=зднее даты конца.';
    END IF;
    IF (NEW.is_extended = TRUE) THEN
        RAISE EXCEPTION 'Интересуют только не продленные проверки';
    END IF;
    RETURN NEW;
END;
$BODY$;

DROP TRIGGER IF EXISTS "Корректность данных" ON test.checkout_trigger;
CREATE TRIGGER "Корректность данных"
    BEFORE INSERT OR UPDATE ON test.checkout_trigger
    FOR EACH ROW
    EXECUTE FUNCTION "Проверка корректных данных"();

TRUNCATE test.checkout_check, test.checkout_trigger RESTART IDENTITY;
/*
--Check
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY ON)
INSERT INTO test.checkout_check (employee_id, zaivlenie_id, zaivleniestatus_id, start_date, end_date, is_extended)
SELECT
    (random() * 100)::int,
    (random() * 100)::int,
    1,
    '1970-01-01'::date + (random() * 10000)::int,
    '2020-01-01'::date + (random() * 1000)::int,
    FALSE
FROM generate_series(1, 100000);
*/

--Триггер
EXPLAIN (ANALYZE, TIMING OFF, SUMMARY ON)
INSERT INTO test.checkout_trigger (employee_id, zaivlenie_id, zaivleniestatus_id, start_date, end_date, is_extended)
SELECT
    (random() * 100)::int,
    (random() * 100)::int,
    1,
    '1970-01-01'::date + (random() * 10000)::int,
    '2020-01-01'::date + (random() * 1000)::int,
    FALSE
FROM generate_series(1, 100000);




GRANT USAGE, CREATE ON SCHEMA audit TO app_owner;

SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS audit.temp_access_log (
    log_id BIGSERIAL PRIMARY KEY,
    request_time TIMESTAMPTZ NOT NULL DEFAULT now(),
    caller_role NAME NOT NULL,
    operation TEXT NOT NULL,
    duration_min INT NOT NULL CHECK (duration_min > 0),
    expires_at TIMESTAMPTZ NOT NULL,
    granted BOOLEAN NOT NULL DEFAULT FALSE,
    reason TEXT
);

REVOKE ALL ON audit.temp_access_log FROM PUBLIC;
REVOKE ALL ON SEQUENCE audit.temp_access_log_log_id_seq FROM PUBLIC;
GRANT SELECT ON audit.temp_access_log TO auditor;
GRANT SELECT ON SEQUENCE audit.temp_access_log_log_id_seq TO auditor;

CREATE INDEX IF NOT EXISTS idx_temp_access_log_lookup
    ON audit.temp_access_log (caller_role, operation, granted, expires_at DESC);

CREATE TABLE IF NOT EXISTS audit.temp_privilege_allowlist (
    operation TEXT NOT NULL,
    role_name NAME NOT NULL,
    PRIMARY KEY (operation, role_name)
);

REVOKE ALL ON audit.temp_privilege_allowlist FROM PUBLIC;
GRANT SELECT ON audit.temp_privilege_allowlist TO auditor;

INSERT INTO audit.temp_privilege_allowlist(operation, role_name)
VALUES ('delete_zaivlenie', 'writer')
ON CONFLICT DO NOTHING;

CREATE OR REPLACE FUNCTION app.has_temp_privilege(p_operation TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_until_epoch TEXT;
    v_op TEXT;
    v_until TIMESTAMPTZ;
    v_caller NAME := session_user;
    v_grant_exists BOOLEAN;
BEGIN
    v_until_epoch := current_setting('app.temp_privilege_until', true);
    v_op := current_setting('app.temp_privilege_op', true);
    IF v_until_epoch IS NULL OR v_until_epoch = '' THEN
        RETURN FALSE;
    END IF;
    IF v_op IS DISTINCT FROM p_operation THEN
        RETURN FALSE;
    END IF;
    BEGIN
        v_until := to_timestamp(v_until_epoch::double precision);
    EXCEPTION WHEN others THEN
        RETURN FALSE;
    END;
    IF v_until <= now() THEN
        RETURN FALSE;
    END IF;
    SELECT EXISTS (
        SELECT 1
          FROM audit.temp_access_log l
         WHERE l.caller_role = v_caller
           AND l.operation = p_operation
           AND l.granted = TRUE
           AND l.expires_at = v_until
           AND l.expires_at > now()
    ) INTO v_grant_exists;
    RETURN v_grant_exists;
END;
$$;
ALTER FUNCTION app.has_temp_privilege(TEXT) OWNER TO app_owner;
REVOKE ALL ON FUNCTION app.has_temp_privilege(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.has_temp_privilege(TEXT) TO app_writer, app_owner;

CREATE OR REPLACE FUNCTION app.request_temp_privilege(
    operation_name TEXT,
    duration_min INT
) RETURNS TIMESTAMPTZ
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, app, public
AS $$
DECLARE
    v_caller NAME := session_user;
    v_allowed BOOLEAN;
    v_expires TIMESTAMPTZ;
    v_reason TEXT;
BEGIN
    IF operation_name IS NULL OR operation_name = '' THEN v_reason := 'operation_name is empty';
        INSERT INTO audit.temp_access_log(caller_role, operation, duration_min, expires_at, granted, reason)
        VALUES (v_caller, COALESCE(operation_name, '<empty>'), 1, now(), FALSE, v_reason);
        RETURN NULL;
    END IF;
    IF duration_min IS NULL OR duration_min <= 0 THEN
        v_reason := format('duration_min must be > 0, got %s', duration_min);
        INSERT INTO audit.temp_access_log(caller_role, operation, duration_min, expires_at, granted, reason)
        VALUES (v_caller, operation_name, 1, now(), FALSE, v_reason);
        RETURN NULL;
    END IF;
    SELECT EXISTS (
        SELECT 1
          FROM audit.temp_privilege_allowlist a
          WHERE a.operation = operation_name AND a.role_name IN (session_user, current_user)
    ) INTO v_allowed;
    v_expires := now() + make_interval(mins => duration_min);
    IF NOT v_allowed THEN
        v_reason := format('operation "%s" not allowed for role "%s"', operation_name, v_caller);
        INSERT INTO audit.temp_access_log(caller_role, operation, duration_min, expires_at, granted, reason)
        VALUES (v_caller, operation_name, duration_min, v_expires, FALSE, v_reason);
        RETURN NULL;
    END IF;
    PERFORM set_config('app.temp_privilege_op', operation_name, false);
    PERFORM set_config('app.temp_privilege_until', extract(epoch FROM v_expires)::text, false);
    INSERT INTO audit.temp_access_log(caller_role, operation, duration_min, expires_at, granted, reason)
    VALUES (v_caller, operation_name, duration_min, v_expires, TRUE, NULL);
    RETURN v_expires;
END;
$$;
ALTER FUNCTION app.request_temp_privilege(TEXT, INT) OWNER TO app_owner;
REVOKE ALL ON FUNCTION app.request_temp_privilege(TEXT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.request_temp_privilege(TEXT, INT) TO app_writer, app_owner;

DROP POLICY IF EXISTS zaivlenie_delete ON app.zaivlenie;
CREATE POLICY zaivlenie_delete ON app.zaivlenie
    FOR DELETE TO app_writer, app_owner
    USING (
        segment_id = app.current_segment_id()
        AND app.has_temp_privilege('delete_zaivlenie')
    );
RESET ROLE;





RESET ROLE;
GRANT CREATE, USAGE ON SCHEMA audit TO app_owner;
SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS audit.function_calls(
    log_id SERIAL PRIMARY KEY,
    call_time TIMESTAMP DEFAULT now(),
    function_name TEXT NOT NULL,
    caller_role VARCHAR(100),
    input_params TEXT,
    success BOOLEAN NOT NULL
);

REVOKE ALL ON audit.function_calls FROM PUBLIC;
REVOKE ALL ON SEQUENCE audit.function_calls_log_id_seq FROM PUBLIC;
GRANT SELECT ON audit.function_calls TO auditor;
GRANT SELECT ON SEQUENCE audit.function_calls_log_id_seq TO auditor;

CREATE OR REPLACE FUNCTION audit.log_function_call(
    p_function_name TEXT,
    p_caller_role   VARCHAR(100),
    p_input_params  TEXT,
    p_success       BOOLEAN
)
RETURNS void
SECURITY DEFINER
SET search_path = pg_catalog, audit
LANGUAGE plpgsql
AS $body$
BEGIN
    INSERT INTO audit.function_calls(function_name, caller_role, input_params, success)
    VALUES (p_function_name, p_caller_role, p_input_params, p_success);
END;
$body$;

ALTER FUNCTION audit.log_function_call(text, varchar, text, boolean)
    OWNER TO app_owner;
REVOKE ALL ON FUNCTION audit.log_function_call(text, varchar, text, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION audit.log_function_call(text, varchar, text, boolean)
    TO app_owner, dml_admin;

RESET ROLE;


BEGIN;
CREATE OR REPLACE FUNCTION app.insert_our_zaivlenie(
    p_register_id integer,
    p_number varchar(15),
    p_filing_date date,
    p_content text,
    p_registration_date date,
    p_status_id integer,
    p_is_extended boolean DEFAULT FALSE
)
RETURNS integer
SECURITY DEFINER
SET search_path = pg_catalog, app, ref, audit, pg_temp
LANGUAGE plpgsql
AS $body$
DECLARE
    v_id integer;
    v_params text;
BEGIN
    v_params := format('register_id: %s, number: %s, filing_date: %s, registration_date: %s, status_id: %s', 
        p_register_id, p_number, p_filing_date, p_registration_date, p_status_id);
    BEGIN
        IF p_register_id IS NULL THEN
            RAISE EXCEPTION 'Заявление создал невидимка? Где заявитель?';
        END IF;
        IF p_number IS NULL OR btrim(p_number) = '' THEN
            RAISE EXCEPTION 'О заявлении-призраке ходят легенды. Где номер?';
        END IF;
        IF p_filing_date IS NULL OR p_registration_date IS NULL THEN
            RAISE EXCEPTION 'Историки не просто так цепляются за даты. И мы будем. Где дата подачи и регистрации?';
        END IF;
        IF p_status_id IS NULL THEN
            RAISE EXCEPTION 'А зачем нам статус заявления?';
        END IF;
        IF p_number = '0' THEN
            RAISE EXCEPTION 'Нулевое заявление - расследование также нулевое';
        END IF;
        IF p_registration_date < p_filing_date THEN
            RAISE EXCEPTION 'А почему Вы не рассказали о своей карманной машине времени? У Вас ее нет? А почему дата регистрации старше подачи?';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM app.register WHERE register_id = p_register_id) THEN
            RAISE EXCEPTION 'Точно заявитель-невидимка. Таких не существует.';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ref.zaivlenieStatus WHERE zaivlenieStatus_id = p_status_id) THEN
            RAISE EXCEPTION 'Такой статус заявления не существует. Не путайте людей.';
        END IF;
        IF EXISTS (SELECT 1 FROM app.zaivlenie WHERE number = p_number) THEN
            RAISE EXCEPTION 'Заявление с таким номером уже существует';
        END IF;
        
        INSERT INTO app.zaivlenie(register_id, number, filing_date, content, registration_date, zaivlenieStatus_id, is_extended)
        VALUES (p_register_id, p_number, p_filing_date, p_content, p_registration_date, p_status_id, COALESCE(p_is_extended, FALSE))
        RETURNING zaivlenie_id INTO v_id;
        
        PERFORM audit.log_function_call('app.insert_our_zaivlenie', current_user::varchar, v_params, true);
        RETURN v_id;
        
    EXCEPTION WHEN OTHERS THEN
        PERFORM audit.log_function_call('app.insert_our_zaivlenie', current_user::varchar, v_params || ' | ERROR: ' || SQLERRM, false);
        RETURN NULL; 
    END;
END;
$body$;
ALTER FUNCTION app.insert_our_zaivlenie(integer, varchar, date, text, date, integer, boolean)OWNER TO app_owner;
REVOKE ALL ON FUNCTION app.insert_our_zaivlenie(integer, varchar, date, text, date, integer, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.insert_our_zaivlenie(integer, varchar, date, text, date, integer, boolean) TO app_writer, dml_admin;
COMMIT;


BEGIN;
CREATE OR REPLACE FUNCTION app.insert_criminal_case(
    p_postanovlenie_id integer,
    p_number varchar(15),
    p_employee_id integer,
    p_date_of_initiation date,
    p_case_status_id integer,
    p_closing_date date DEFAULT NULL,
    p_date_of_the_crime date DEFAULT NULL,
    p_place_of_the_crime text DEFAULT NULL,
    p_content text DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, app, ref, audit, pg_temp
AS $body$
DECLARE
    v_id integer;
    v_type text;
    v_params text;
BEGIN
    v_params := format('postanovlenie_id: %s, number: %s, employee_id: %s, date_of_initiation: %s, case_status_id: %s', 
        p_postanovlenie_id, p_number, p_employee_id, p_date_of_initiation, p_case_status_id);
    BEGIN
        IF p_postanovlenie_id IS NULL THEN
            RAISE EXCEPTION 'Должен быть номер постановления';
        END IF;
        IF p_number IS NULL OR btrim(p_number) = '' THEN
            RAISE EXCEPTION 'Должен быть номер дела';
        END IF;
        IF p_employee_id IS NULL THEN
            RAISE EXCEPTION 'Должен быть сотрудник';
        END IF;
        IF p_date_of_initiation IS NULL THEN
            RAISE EXCEPTION 'Дата возбуждения дела обязательна';
        END IF;
        IF p_case_status_id IS NULL THEN
            RAISE EXCEPTION 'Статус дела обязателен';
        END IF;
        SELECT type INTO v_type
        FROM app.postanovlenie
        WHERE postanovlenie_id = p_postanovlenie_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Нет такого постановления';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM app.employee WHERE employee_id = p_employee_id) THEN
            RAISE EXCEPTION 'Нет такого сотрудника';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ref.caseStatus WHERE caseStatus_id = p_case_status_id) THEN
            RAISE EXCEPTION 'Статус дела не найден';
        END IF;
        IF v_type = 'Об отказе возбуждения дела' THEN
            RAISE EXCEPTION 'Нельзя создать дело на постановление, которое говорит, что дело возбуждать не будем';
        END IF;
        IF p_closing_date IS NOT NULL AND p_closing_date < p_date_of_initiation THEN
            RAISE EXCEPTION 'Дата закрытия раньше даты возбуждения';
        END IF;
        IF p_date_of_the_crime IS NOT NULL AND p_date_of_the_crime > p_date_of_initiation THEN
            RAISE EXCEPTION 'Дата преступления позже даты возбуждения дела (это как, на будущее?)';
        END IF;
        IF EXISTS (SELECT 1 FROM app.criminalCase WHERE number = p_number) THEN
            RAISE EXCEPTION 'Дело с таким номером уже существует';
        END IF;
        
        INSERT INTO app.criminalCase(number, postanovlenie_id, employee_id, date_of_initiation, closing_date, caseStatus_id, date_of_the_crime,place_of_the_crime, content)
        VALUES (p_number, p_postanovlenie_id, p_employee_id, p_date_of_initiation, p_closing_date, p_case_status_id, p_date_of_the_crime, p_place_of_the_crime, p_content)
        RETURNING criminalCase_id INTO v_id;

        PERFORM audit.log_function_call('app.insert_criminal_case', current_user::varchar, v_params, true);

        RETURN v_id;
    EXCEPTION WHEN OTHERS THEN
        PERFORM audit.log_function_call('app.insert_criminal_case', current_user::varchar, v_params || ' | ERROR: ' || SQLERRM, false);
        RETURN NULL; 
    END;
END;
$body$;
ALTER FUNCTION app.insert_criminal_case(integer, varchar, integer, date, integer, date, date, text, text) OWNER TO app_owner;
REVOKE ALL ON FUNCTION app.insert_criminal_case(integer, varchar, integer, date, integer, date, date, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.insert_criminal_case(integer, varchar, integer, date, integer, date, date, text, text) TO app_writer, dml_admin;
COMMIT;


BEGIN;
CREATE OR REPLACE FUNCTION app.insert_register(
    p_last_name varchar(50),
    p_name varchar(50),
    p_middle_name varchar(50),
    p_birthday date,
    p_passport_id integer,
    p_registration_address varchar(200),
    p_residential_address varchar(200),
    p_gender varchar(1)
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, app, ref, audit, pg_temp
AS $body$
DECLARE
    v_id integer;
    v_params text;
BEGIN
    v_params := format('last_name: %s, name: %s, birthday: %s, passport_id: %s, gender: %s', 
        p_last_name, p_name, p_birthday, p_passport_id, p_gender);
    BEGIN
        IF p_last_name IS NULL OR btrim(p_last_name) = '' THEN
            RAISE EXCEPTION 'Фамилия не может быть пустой';
        END IF;
        IF p_name IS NULL OR btrim(p_name) = '' THEN
            RAISE EXCEPTION 'Имя не может быть пустым';
        END IF;
        IF p_birthday IS NULL THEN
            RAISE EXCEPTION 'Дата рождения обязательна';
        END IF;
        IF p_passport_id IS NULL THEN
            RAISE EXCEPTION 'Где паспорт?';
        END IF;
        IF p_registration_address IS NULL OR btrim(p_registration_address) = '' THEN
            RAISE EXCEPTION 'Адрес регистрации обязателен.';
        END IF;
        IF p_residential_address IS NULL OR btrim(p_residential_address) = '' THEN
            RAISE EXCEPTION 'Адрес проживания обязателен.';
        END IF;
        IF p_gender IS NULL OR p_gender NOT IN ('М', 'Ж') THEN
            RAISE EXCEPTION 'Пол должен быть ''М'' или ''Ж''. Конституцию РФ читали?';
        END IF;
        IF p_birthday > CURRENT_DATE THEN
            RAISE EXCEPTION 'Да я, как вижу, у нас путешественник во времени здесь (родился в будущем).';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM app.passport WHERE passport_id = p_passport_id) THEN
            RAISE EXCEPTION 'Паспорт не найден';
        END IF;
        IF EXISTS (SELECT 1 FROM app.register WHERE passport_id = p_passport_id) THEN
            RAISE EXCEPTION 'Паспорт прикреплён к другому человеку, один паспорт - один человек';
        END IF;
        
        INSERT INTO app.register(last_name, name, middle_name, birthday, passport_id,registration_address, residential_address, gender)
        VALUES (p_last_name, p_name, p_middle_name, p_birthday, p_passport_id,p_registration_address, p_residential_address, p_gender)
        RETURNING register_id INTO v_id;

        PERFORM audit.log_function_call('app.insert_register', current_user::varchar, v_params, true);
        
        RETURN v_id;
    EXCEPTION WHEN OTHERS THEN
        PERFORM audit.log_function_call('app.insert_register', current_user::varchar, v_params || ' | ERROR: ' || SQLERRM, false);
        RETURN NULL; 
    END;
END;
$body$;
ALTER FUNCTION app.insert_register(varchar, varchar, varchar, date, integer, varchar, varchar, varchar) OWNER TO app_owner;
REVOKE ALL ON FUNCTION app.insert_register(varchar, varchar, varchar, date, integer, varchar, varchar, varchar) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION app.insert_register(varchar, varchar, varchar, date, integer, varchar, varchar, varchar) TO app_writer, dml_admin;
COMMIT;



SET ROLE app_owner;

CREATE OR REPLACE VIEW app.v_zaivlenie_work
WITH (security_barrier = true)
AS
SELECT
    z.zaivlenie_id,
    z.register_id,
    z.number,
    z.filing_date,
    z.registration_date,
    z.zaivlenieStatus_id
FROM app.zaivlenie z
WHERE z.segment_id = app.current_segment_id() AND z.zaivlenieStatus_id != 4
WITH CHECK OPTION;

CREATE OR REPLACE VIEW app.v_checkout_work
WITH (security_barrier = true)
AS
SELECT
    c.checkout_id,
    c.number,
    c.employee_id,
    c.zaivlenie_id,
    c.start_date,
    c.checkoutStatus_id
FROM app.checkout c
WHERE c.segment_id = app.current_segment_id()
WITH CHECK OPTION;

CREATE OR REPLACE VIEW app.v_criminalcase_work
WITH (security_barrier = true)
AS
SELECT
    cc.criminalCase_id,
    cc.number,
    cc.postanovlenie_id,
    cc.employee_id,
    cc.date_of_initiation,
    cc.closing_date,
    cc.caseStatus_id
FROM app.criminalCase cc
WHERE cc.segment_id = app.current_segment_id()
WITH CHECK OPTION;

CREATE OR REPLACE VIEW app.v_expertise_work
WITH (security_barrier = true)
AS
SELECT
    e.expertise_id,
    e.number,
    e.typeOfExpertise_id,
    e.employee_id,
    e.start_date,
    e.end_date
FROM app.expertise e
WHERE e.segment_id = app.current_segment_id()
WITH CHECK OPTION;


CREATE OR REPLACE VIEW ref.v_report_zaivlenie_by_status
WITH (security_barrier = true)
AS
SELECT
    z.zaivlenieStatus_id,
    count(*) AS cnt,
    min(z.registration_date) AS first_date,
    max(z.registration_date) AS last_date
FROM app.v_zaivlenie_work z
GROUP BY z.zaivlenieStatus_id;

CREATE OR REPLACE VIEW ref.v_report_checkout_by_status
WITH (security_barrier = true)
AS
SELECT
    c.checkoutStatus_id,
    c.employee_id,
    count(*) AS cnt,
    min(c.start_date) AS first_start,
    max(c.start_date) AS last_start
FROM app.v_checkout_work c
GROUP BY c.checkoutStatus_id, c.employee_id;


CREATE OR REPLACE VIEW ref.v_report_criminalcase_by_status
WITH (security_barrier = true)
AS
SELECT
    cc.caseStatus_id,
    count(*) AS cnt,
    min(cc.date_of_initiation) AS first_init,
    max(cc.date_of_initiation) AS last_init
FROM app.v_criminalcase_work cc
GROUP BY cc.caseStatus_id;


CREATE OR REPLACE VIEW ref.v_report_expertise_by_type
WITH (security_barrier = true)
AS
SELECT
    e.typeOfExpertise_id,
    e.employee_id,
    count(*) AS cnt,
    min(e.start_date) AS first_start,
    max(e.start_date) AS last_start
FROM app.v_expertise_work e
GROUP BY e.typeOfExpertise_id, e.employee_id;

RESET ROLE;


GRANT SELECT, INSERT, UPDATE, DELETE ON app.v_zaivlenie_work TO app_writer, app_owner, dml_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.v_checkout_work TO app_writer, app_owner, dml_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.v_criminalcase_work TO app_writer, app_owner, dml_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.v_expertise_work TO app_writer, app_owner, dml_admin;

GRANT SELECT ON app.v_zaivlenie_work TO app_reader;
GRANT SELECT ON app.v_checkout_work TO app_reader;
GRANT SELECT ON app.v_criminalcase_work TO app_reader;
GRANT SELECT ON app.v_expertise_work TO app_reader;

GRANT SELECT ON ref.v_report_zaivlenie_by_status TO app_reader, app_writer, app_owner, dml_admin, auditor;
GRANT SELECT ON ref.v_report_checkout_by_status TO app_reader, app_writer, app_owner, dml_admin, auditor;
GRANT SELECT ON ref.v_report_criminalcase_by_status TO app_reader, app_writer, app_owner, dml_admin, auditor;
GRANT SELECT ON ref.v_report_expertise_by_type TO app_reader, app_writer, app_owner, dml_admin, auditor;




GRANT USAGE, CREATE ON SCHEMA audit TO app_owner;
GRANT USAGE ON SCHEMA audit TO auditor;

SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS audit.row_change_log (
    log_id BIGSERIAL   PRIMARY KEY,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    changed_by NAME NOT NULL,
    table_name TEXT NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('UPDATE', 'DELETE')),
    record_pk TEXT,
    old_data JSONB,
    new_data JSONB
);

REVOKE ALL ON audit.row_change_log FROM PUBLIC;
REVOKE ALL ON SEQUENCE audit.row_change_log_log_id_seq FROM PUBLIC;
GRANT SELECT ON audit.row_change_log TO auditor;
GRANT SELECT ON SEQUENCE audit.row_change_log_log_id_seq TO auditor;

CREATE OR REPLACE FUNCTION audit.hash_value(p_val TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT 'sha256:' || encode(
        digest(
            coalesce(nullif(current_setting('app.crypto_key', true), ''), 'audit-fallback-key') || coalesce(p_val, ''),'sha256'),'hex');
$$;

REVOKE ALL ON FUNCTION audit.hash_value(TEXT) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION audit.hash_value(TEXT) TO app_owner;

CREATE OR REPLACE FUNCTION audit.trg_employee_audit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, public
AS $$
DECLARE
    v_old jsonb;
    v_new jsonb;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD);
        IF v_old ? 'email' 
		THEN v_old := jsonb_set(v_old, ARRAY['email'], to_jsonb(audit.hash_value(v_old ->> 'email')), true);
        END IF;
        IF v_old ? 'phone' 
		THEN v_old := jsonb_set(v_old, ARRAY['phone'], to_jsonb(audit.hash_value(v_old ->> 'phone')), true);
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        v_new := to_jsonb(NEW);
        IF v_new ? 'email' 
		THEN v_new := jsonb_set(v_new, ARRAY['email'], to_jsonb(audit.hash_value(v_new ->> 'email')), true);
        END IF;
        IF v_new ? 'phone' 
		THEN v_new := jsonb_set(v_new, ARRAY['phone'], to_jsonb(audit.hash_value(v_new ->> 'phone')), true);
        END IF;
    END IF;
    INSERT INTO audit.row_change_log (changed_by, table_name, operation, record_pk, old_data, new_data) 
	VALUES (
        session_user, TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, TG_OP,
        CASE WHEN TG_OP = 'DELETE' THEN (to_jsonb(OLD) ->> 'employee_id')::text
             ELSE (to_jsonb(NEW) ->> 'employee_id')::text END, v_old, v_new
    );
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION audit.trg_employee_audit() FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION audit.trg_employee_audit() TO app_owner;

CREATE OR REPLACE FUNCTION audit.trg_zaivlenie_audit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, public
AS $$
DECLARE
    v_old jsonb;
    v_new jsonb;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD);
        IF v_old ? 'content' 
		THEN v_old := jsonb_set(v_old, ARRAY['content'],to_jsonb(audit.hash_value(v_old ->> 'content')), true);
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        v_new := to_jsonb(NEW);
        IF v_new ? 'content' 
		THEN v_new := jsonb_set(v_new, ARRAY['content'], to_jsonb(audit.hash_value(v_new ->> 'content')), true);
        END IF;
    END IF;
    INSERT INTO audit.row_change_log (changed_by, table_name, operation, record_pk, old_data, new_data) 
	VALUES (
        session_user, TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, TG_OP,
        CASE WHEN TG_OP = 'DELETE' THEN (to_jsonb(OLD) ->> 'zaivlenie_id')::text
             ELSE (to_jsonb(NEW) ->> 'zaivlenie_id')::text END,v_old, v_new
    );
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION audit.trg_zaivlenie_audit() FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION audit.trg_zaivlenie_audit() TO app_owner;

CREATE OR REPLACE FUNCTION audit.trg_criminalcase_audit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit, public
AS $$
DECLARE
    v_old jsonb;
    v_new jsonb;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old := to_jsonb(OLD);
        IF v_old ? 'content' 
		 THEN v_old := jsonb_set(v_old, ARRAY['content'], to_jsonb(audit.hash_value(v_old ->> 'content')), true);
        END IF;
        IF v_old ? 'place_of_the_crime' 
		 THEN v_old := jsonb_set(v_old, ARRAY['place_of_the_crime'], to_jsonb(audit.hash_value(v_old ->> 'place_of_the_crime')), true);
        END IF;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        v_new := to_jsonb(NEW);
        IF v_new ? 'content' 
		 THEN v_new := jsonb_set(v_new, ARRAY['content'], to_jsonb(audit.hash_value(v_new ->> 'content')), true);
        END IF;
        IF v_new ? 'place_of_the_crime' 
		 THEN v_new := jsonb_set(v_new, ARRAY['place_of_the_crime'], to_jsonb(audit.hash_value(v_new ->> 'place_of_the_crime')), true);
        END IF;
    END IF;
    INSERT INTO audit.row_change_log (changed_by, table_name, operation, record_pk, old_data, new_data) 
	VALUES (
        session_user, TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, TG_OP,
        CASE WHEN TG_OP = 'DELETE' THEN (to_jsonb(OLD) ->> 'criminalcase_id')::text
             ELSE (to_jsonb(NEW) ->> 'criminalcase_id')::text END, v_old, v_new
    );
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION audit.trg_criminalcase_audit() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION audit.trg_criminalcase_audit() TO app_owner;

DROP TRIGGER IF EXISTS trg_employee_audit ON app.employee;
CREATE TRIGGER trg_employee_audit
    AFTER UPDATE OR DELETE ON app.employee
    FOR EACH ROW
    EXECUTE FUNCTION audit.trg_employee_audit();

DROP TRIGGER IF EXISTS trg_zaivlenie_audit ON app.zaivlenie;
CREATE TRIGGER trg_zaivlenie_audit
    AFTER UPDATE OR DELETE ON app.zaivlenie
    FOR EACH ROW
    EXECUTE FUNCTION audit.trg_zaivlenie_audit();

DROP TRIGGER IF EXISTS trg_criminalcase_audit ON app.criminalCase;
CREATE TRIGGER trg_criminalcase_audit
    AFTER UPDATE OR DELETE ON app.criminalCase
    FOR EACH ROW
    EXECUTE FUNCTION audit.trg_criminalcase_audit();

RESET ROLE;



ANALYZE app.zaivlenie;
ANALYZE app.checkout;
ANALYZE app.expertise;
ANALYZE app.employee;

GRANT USAGE   ON SCHEMA ref TO auditor;
GRANT SELECT  ON ref.v_report_expertise_by_type TO auditor;
GRANT EXECUTE ON FUNCTION app.current_segment_id() TO auditor;

CREATE OR REPLACE FUNCTION public.run_perf_test(
    p_query TEXT,
    p_rls_status TEXT
) RETURNS TABLE (
    query_name   TEXT,
    rls_state    TEXT,
    exec_time_ms NUMERIC,
    shared_hit   INT,
    shared_read  INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_plan json;
BEGIN
    EXECUTE 'SET LOCAL plan_cache_mode = force_custom_plan';
    EXECUTE p_query;
    EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || p_query INTO v_plan;
    query_name := left(p_query, 35) || '...';
    rls_state := p_rls_status;
    exec_time_ms := (v_plan->0->'Plan'->>'Actual Total Time')::numeric;
    shared_hit := COALESCE((v_plan->0->'Plan'->>'Shared Hit Blocks')::int, 0);
    shared_read := COALESCE((v_plan->0->'Plan'->>'Shared Read Blocks')::int, 0);
    RETURN NEXT;
END;
$$;

DROP TABLE IF EXISTS public.perf_results;
CREATE TABLE public.perf_results (
    query_id     TEXT,
    rls_state    TEXT,
    exec_time_ms NUMERIC,
    shared_hit   INT,
    shared_read  INT
);
GRANT INSERT, SELECT ON public.perf_results TO app_writer, auditor;

DROP INDEX IF EXISTS app.idx_zaivlenie_seg_status_regdate;
CREATE INDEX idx_zaivlenie_seg_status_regdate
    ON app.zaivlenie(segment_id, zaivlenieStatus_id, registration_date DESC);

DROP INDEX IF EXISTS app.idx_checkout_seg_emp_status_startdate;
CREATE INDEX idx_checkout_seg_emp_status_startdate
    ON app.checkout(segment_id, employee_id, checkoutStatus_id, start_date DESC);

DROP INDEX IF EXISTS app.idx_expertise_seg_type_emp_startdate;
CREATE INDEX idx_expertise_seg_type_emp_startdate
    ON app.expertise(segment_id, typeOfExpertise_id, employee_id, start_date);

ANALYZE app.zaivlenie;
ANALYZE app.checkout;
ANALYZE app.expertise;

ALTER TABLE app.zaivlenie NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie DISABLE  ROW LEVEL SECURITY;
ALTER TABLE app.checkout  NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  DISABLE  ROW LEVEL SECURITY;
ALTER TABLE app.expertise NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.expertise DISABLE  ROW LEVEL SECURITY;

SET SESSION AUTHORIZATION writer;
SET ROLE app_writer;

INSERT INTO public.perf_results
SELECT 'Заявления по статусу', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT zaivlenie_id, number, registration_date FROM app.zaivlenie WHERE segment_id = 1 AND zaivlenieStatus_id = 3 ORDER BY registration_date DESC LIMIT 20',
    'RLS OFF'
);

INSERT INTO public.perf_results
SELECT 'Проверки + заявления', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT c.checkout_id, c.number, z.number AS zaiv_number, c.start_date FROM app.checkout c JOIN app.zaivlenie z ON z.zaivlenie_id = c.zaivlenie_id WHERE c.segment_id = 1 AND c.employee_id = 9 AND c.checkoutStatus_id IN (1, 2) ORDER BY c.start_date DESC LIMIT 50',
    'RLS OFF'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

SET SESSION AUTHORIZATION audi;
SET ROLE auditor;

INSERT INTO public.perf_results
SELECT 'Отчёт по экспертизам', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT * FROM ref.v_report_expertise_by_type ORDER BY typeOfExpertise_id',
    'RLS OFF'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

ALTER TABLE app.zaivlenie ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie FORCE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  FORCE ROW LEVEL SECURITY;
ALTER TABLE app.expertise ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.expertise FORCE ROW LEVEL SECURITY;

SET SESSION AUTHORIZATION writer;
SET ROLE app_writer;
SELECT app.set_session_ctx(1, 'writer');

INSERT INTO public.perf_results
SELECT 'Заявления по статусу', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT zaivlenie_id, number, registration_date FROM app.zaivlenie WHERE segment_id = 1 AND zaivlenieStatus_id = 3 ORDER BY registration_date DESC LIMIT 20',
    'RLS ON'
);

INSERT INTO public.perf_results
SELECT 'Проверки + заявления', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT c.checkout_id, c.number, z.number AS zaiv_number, c.start_date FROM app.checkout c JOIN app.zaivlenie z ON z.zaivlenie_id = c.zaivlenie_id WHERE c.segment_id = 1 AND c.employee_id = 9 AND c.checkoutStatus_id IN (1, 2) ORDER BY c.start_date DESC LIMIT 50',
    'RLS ON'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

SET SESSION AUTHORIZATION audi;
SET ROLE auditor;

INSERT INTO public.perf_results
SELECT 'Отчёт по экспертизам', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT * FROM ref.v_report_expertise_by_type ORDER BY typeOfExpertise_id',
    'RLS ON'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

ALTER TABLE app.zaivlenie NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie DISABLE  ROW LEVEL SECURITY;
ALTER TABLE app.checkout  NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  DISABLE  ROW LEVEL SECURITY;
ALTER TABLE app.expertise NO FORCE ROW LEVEL SECURITY;
ALTER TABLE app.expertise DISABLE  ROW LEVEL SECURITY;

DROP INDEX IF EXISTS app.idx_zaivlenie_seg_status_regdate;
DROP INDEX IF EXISTS app.idx_checkout_seg_emp_status_startdate;
DROP INDEX IF EXISTS app.idx_expertise_seg_type_emp_startdate;

ANALYZE app.zaivlenie;
ANALYZE app.checkout;
ANALYZE app.expertise;

SET SESSION AUTHORIZATION writer;
SET ROLE app_writer;

INSERT INTO public.perf_results
SELECT 'Заявления по статусу', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT zaivlenie_id, number, registration_date FROM app.zaivlenie WHERE segment_id = 1 AND zaivlenieStatus_id = 3 ORDER BY registration_date DESC LIMIT 20',
    'RLS OFF, без индекса'
);

INSERT INTO public.perf_results
SELECT 'Проверки + заявления', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT c.checkout_id, c.number, z.number AS zaiv_number, c.start_date FROM app.checkout c JOIN app.zaivlenie z ON z.zaivlenie_id = c.zaivlenie_id WHERE c.segment_id = 1 AND c.employee_id = 9 AND c.checkoutStatus_id IN (1, 2) ORDER BY c.start_date DESC LIMIT 50',
    'RLS OFF, без индекса'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

SET SESSION AUTHORIZATION audi;
SET ROLE auditor;

INSERT INTO public.perf_results
SELECT 'Отчёт по экспертизам', rls_state, exec_time_ms, shared_hit, shared_read
FROM public.run_perf_test(
    'SELECT * FROM ref.v_report_expertise_by_type ORDER BY typeOfExpertise_id',
    'RLS OFF, без индекса'
);

RESET ROLE;
RESET SESSION AUTHORIZATION;

CREATE INDEX idx_zaivlenie_seg_status_regdate
    ON app.zaivlenie(segment_id, zaivlenieStatus_id, registration_date DESC);
CREATE INDEX idx_checkout_seg_emp_status_startdate
    ON app.checkout(segment_id, employee_id, checkoutStatus_id, start_date DESC);
CREATE INDEX idx_expertise_seg_type_emp_startdate
    ON app.expertise(segment_id, typeOfExpertise_id, employee_id, start_date);

ANALYZE app.zaivlenie;
ANALYZE app.checkout;
ANALYZE app.expertise;

ALTER TABLE app.zaivlenie ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.zaivlenie FORCE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.checkout  FORCE ROW LEVEL SECURITY;
ALTER TABLE app.expertise ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.expertise FORCE ROW LEVEL SECURITY;

SELECT query_id, rls_state, exec_time_ms, shared_hit, shared_read
FROM public.perf_results
ORDER BY
    CASE query_id
        WHEN 'Заявления по статусу' THEN 1
        WHEN 'Проверки + заявления' THEN 2
        WHEN 'Отчёт по экспертизам' THEN 3
    END,
    CASE rls_state
        WHEN 'RLS OFF' THEN 1
        WHEN 'RLS ON' THEN 2
        WHEN 'RLS OFF, без индекса' THEN 3
    END;

SELECT schemaname, tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'app' AND indexdef ILIKE '%segment_id%'
ORDER BY tablename, indexname;




GRANT USAGE, CREATE ON SCHEMA audit TO app_owner;
GRANT USAGE            ON SCHEMA audit TO auditor;

SET ROLE app_owner;

CREATE TABLE IF NOT EXISTS audit.row_change_log (
    log_id BIGSERIAL PRIMARY KEY,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    changed_by NAME NOT NULL,
    table_name TEXT NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('UPDATE','DELETE')),
    record_pk TEXT,
    old_data JSONB,
    new_data JSONB,
    old_phone_hash TEXT,
    new_phone_hash TEXT,
    old_email_hash TEXT,
    new_email_hash TEXT,
    old_content_hash TEXT,
    new_content_hash TEXT,
    old_place_hash TEXT,
    new_place_hash TEXT
);

ALTER TABLE audit.row_change_log
    ADD COLUMN IF NOT EXISTS old_phone_hash   TEXT,
    ADD COLUMN IF NOT EXISTS new_phone_hash   TEXT,
    ADD COLUMN IF NOT EXISTS old_email_hash   TEXT,
    ADD COLUMN IF NOT EXISTS new_email_hash   TEXT,
    ADD COLUMN IF NOT EXISTS old_content_hash TEXT,
    ADD COLUMN IF NOT EXISTS new_content_hash TEXT,
    ADD COLUMN IF NOT EXISTS old_place_hash   TEXT,
    ADD COLUMN IF NOT EXISTS new_place_hash   TEXT;

REVOKE ALL ON audit.row_change_log FROM PUBLIC;
REVOKE ALL ON SEQUENCE audit.row_change_log_log_id_seq FROM PUBLIC;
GRANT SELECT ON audit.row_change_log TO auditor;
GRANT SELECT ON SEQUENCE audit.row_change_log_log_id_seq TO auditor;

CREATE TABLE IF NOT EXISTS audit.row_change_log_archive (
    log_id BIGINT PRIMARY KEY,
    changed_at TIMESTAMPTZ NOT NULL,
    changed_by NAME NOT NULL,
    table_name TEXT NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('UPDATE','DELETE')),
    record_pk TEXT,
    old_data  JSONB,
    new_data JSONB,
    old_phone_hash TEXT,
    new_phone_hash TEXT,
    old_email_hash TEXT,
    new_email_hash TEXT,
    old_content_hash TEXT,
    new_content_hash TEXT,
    old_place_hash TEXT,
    new_place_hash TEXT,
    archived_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

REVOKE ALL ON audit.row_change_log_archive FROM PUBLIC;
GRANT SELECT ON audit.row_change_log_archive TO auditor;
GRANT SELECT, INSERT, DELETE, UPDATE ON audit.row_change_log_archive TO app_owner;

CREATE OR REPLACE FUNCTION audit.backup_audit_logs(days_interval INT)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit
AS $$
DECLARE
    v_cutoff TIMESTAMPTZ;
    v_moved  BIGINT;
BEGIN
    IF days_interval IS NULL OR days_interval < 0 THEN
        RAISE EXCEPTION 'days_interval must be >= 0, got %', days_interval;
    END IF;
    v_cutoff := now() - make_interval(days => days_interval);
    WITH moved AS (
        DELETE FROM audit.row_change_log
         WHERE changed_at < v_cutoff
        RETURNING log_id, changed_at, changed_by, table_name, operation, record_pk,
                  old_data, new_data,
                  old_phone_hash, new_phone_hash,
                  old_email_hash, new_email_hash,
                  old_content_hash, new_content_hash,
                  old_place_hash, new_place_hash
    )
    INSERT INTO audit.row_change_log_archive
        (log_id, changed_at, changed_by, table_name, operation, record_pk,
         old_data, new_data,
         old_phone_hash, new_phone_hash,
         old_email_hash, new_email_hash,
         old_content_hash, new_content_hash,
         old_place_hash, new_place_hash)
    SELECT log_id, changed_at, changed_by, table_name, operation, record_pk,
           old_data, new_data,
           old_phone_hash, new_phone_hash,
           old_email_hash, new_email_hash,
           old_content_hash, new_content_hash,
           old_place_hash, new_place_hash
      FROM moved
    ON CONFLICT (log_id) DO NOTHING;
    GET DIAGNOSTICS v_moved = ROW_COUNT;
    RETURN v_moved;
END;
$$;

ALTER FUNCTION audit.backup_audit_logs(INT) OWNER TO app_owner;
REVOKE ALL ON FUNCTION audit.backup_audit_logs(INT) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION audit.backup_audit_logs(INT) TO app_owner;

RESET ROLE;
