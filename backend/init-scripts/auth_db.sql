
SELECT 'CREATE DATABASE auth_db'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'auth_db')\gexec

\c auth_db


DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role') THEN
        CREATE TYPE user_role AS ENUM ('student', 'professor', 'admin');
    END IF;
END$$;

-- 3. Crear la tabla
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) UNIQUE NOT NULL,
    hashed_password VARCHAR(255) NOT NULL,
    name VARCHAR(100) NOT NULL,
    surname VARCHAR(100) NOT NULL,
    date_of_birth DATE NOT NULL,
    role user_role NOT NULL DEFAULT 'student',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Función y Trigger para el updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

 -- --------------------------------------------------------
-- Users seed data
-- --------------------------------------------------------
INSERT INTO users (id, email, hashed_password, name, surname, date_of_birth, role, is_active) VALUES
-- Student 1
('11111111-0000-0000-0000-000000000001', 'student1@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Carlos', 'Gómez Ruiz', '2001-05-14', 'student', TRUE),
-- Student 2
('11111111-0000-0000-0000-000000000002', 'student2@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Ana', 'Martínez Silva', '2002-11-20', 'student', TRUE),
-- Professor
('11111111-0000-0000-0000-000000000003', 'professor1@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Nuria', 'Romero Palmas', '1978-03-10', 'professor', TRUE),
-- Admin
('11111111-0000-0000-0000-000000000004', 'admin@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Admin', 'System', '1990-01-01', 'admin', TRUE);
-- Alumnos (20 nuevos: student3 a student22)
('11111111-0000-0000-0000-000000000005', 'student3@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Javier', 'Fernández López', '2003-02-18', 'student', TRUE),
('11111111-0000-0000-0000-000000000006', 'student4@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Lucía', 'Sánchez García', '2002-07-09', 'student', TRUE),
('11111111-0000-0000-0000-000000000007', 'student5@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Pablo', 'Pérez Moreno', '2004-01-25', 'student', TRUE),
('11111111-0000-0000-0000-000000000008', 'student6@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Elena', 'Jiménez Navarro', '2001-09-30', 'student', TRUE),
('11111111-0000-0000-0000-000000000009', 'student7@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Alejandro', 'Ruiz Díaz', '2003-12-12', 'student', TRUE),
('11111111-0000-0000-0000-000000000010', 'student8@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'María', 'Hernández Muñoz', '2002-04-04', 'student', TRUE),
('11111111-0000-0000-0000-000000000011', 'student9@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Daniel', 'Álvarez Romero', '2004-06-19', 'student', TRUE),
('11111111-0000-0000-0000-000000000012', 'student10@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Paula', 'Alonso Gutiérrez', '2001-10-15', 'student', TRUE),
('11111111-0000-0000-0000-000000000013', 'student11@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Adrián', 'Torres Domínguez', '2003-08-22', 'student', TRUE),
('11111111-0000-0000-0000-000000000014', 'student12@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Sofía', 'Vázquez Ramos', '2002-03-11', 'student', TRUE),
('11111111-0000-0000-0000-000000000015', 'student13@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Hugo', 'Gil Serrano', '2004-11-03', 'student', TRUE),
('11111111-0000-0000-0000-000000000016', 'student14@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Alba', 'Ramírez Blanco', '2001-01-28', 'student', TRUE),
('11111111-0000-0000-0000-000000000017', 'student15@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Álvaro', 'Molina Morales', '2003-05-07', 'student', TRUE),
('11111111-0000-0000-0000-000000000018', 'student16@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Carmen', 'Suárez Ortega', '2002-09-14', 'student', TRUE),
('11111111-0000-0000-0000-000000000019', 'student17@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Diego', 'Delgado Castro', '2004-04-29', 'student', TRUE),
('11111111-0000-0000-0000-000000000020', 'student18@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Marta', 'Ortiz Rubio', '2001-12-01', 'student', TRUE),
('11111111-0000-0000-0000-000000000021', 'student19@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Liam', 'O''Connor Kelly', '2003-07-16', 'student', TRUE),
('11111111-0000-0000-0000-000000000022', 'student20@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Claudia', 'Marín Sanz', '2002-02-23', 'student', TRUE),
('11111111-0000-0000-0000-000000000023', 'student21@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Mateo', 'Rossi Conti', '2004-08-08', 'student', TRUE),
('11111111-0000-0000-0000-000000000024', 'student22@alum.us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Irene', 'Iglesias Garrido', '2001-06-17', 'student', TRUE),

-- Profesores (5 nuevos: professor2 a professor6)
('11111111-0000-0000-0000-000000000025', 'professor2@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Francisco', 'Castillo Cortés', '1972-05-21', 'professor', TRUE),
('11111111-0000-0000-0000-000000000026', 'professor3@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Beatriz', 'Santos Guerrero', '1981-10-09', 'professor', TRUE),
('11111111-0000-0000-0000-000000000027', 'professor4@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Manuel', 'Lozano Cano', '1968-11-30', 'professor', TRUE),
('11111111-0000-0000-0000-000000000028', 'professor5@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Silvia', 'Prieto Méndez', '1985-04-14', 'professor', TRUE),
('11111111-0000-0000-0000-000000000029', 'professor6@us.es', '$2b$12$eImiTXuWVxfM37uY4JANjOL.81F8RzW67.Z6j5j6J6J6J6J6J6J6J', 'Thomas', 'Müller Weber', '1975-08-02', 'professor', TRUE);
ON CONFLICT (id) DO NOTHING;