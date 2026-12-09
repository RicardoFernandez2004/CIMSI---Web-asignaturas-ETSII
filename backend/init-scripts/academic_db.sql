
SELECT 'CREATE DATABASE academic_db'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'academic_db')\gexec

\c academic_db


CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- Grados
-- ==========================================
CREATE TABLE IF NOT EXISTS degrees (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(20) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    department VARCHAR(255) NOT NULL,
    duration_years SMALLINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE TRIGGER trigger_degrees_updated_at
    BEFORE UPDATE ON degrees
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ==========================================
-- Asignaturas
-- ==========================================
CREATE TABLE IF NOT EXISTS subjects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    degree_id UUID NOT NULL,
    code VARCHAR(20) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    academic_year SMALLINT NOT NULL CHECK (academic_year BETWEEN 1 AND 4),
    semester SMALLINT NOT NULL CHECK (semester IN (1, 2)),
    ects SMALLINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (degree_id) REFERENCES degrees(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_subjects_degree ON subjects (degree_id);


CREATE OR REPLACE TRIGGER trigger_subjects_updated_at
    BEFORE UPDATE ON subjects
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ==========================================
-- Docentes
-- ==========================================
CREATE TABLE IF NOT EXISTS professors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL,
    surname VARCHAR(100) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    department VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);


CREATE OR REPLACE TRIGGER trigger_professors_updated_at
    BEFORE UPDATE ON professors
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ==========================================
-- Relación N:M entre Profesores y Asignaturas
-- ==========================================
CREATE TABLE IF NOT EXISTS subject_teacher (
    professor_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (professor_id, subject_id),
    FOREIGN KEY (professor_id) REFERENCES professors(id) ON DELETE CASCADE,
    FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE
);

-- Al tener PRIMARY KEY (professor_id, subject_id), las búsquedas por professor_id
-- ya están cubiertas por el índice compuesto de la PK. Solo hace falta índice para la segunda columna:
CREATE INDEX IF NOT EXISTS idx_st_subject ON subject_teacher (subject_id);

-- --------------------------------------------------------
-- Degrees seed data
-- --------------------------------------------------------
INSERT INTO degrees (id, code, name, department, duration_years) VALUES
('22222222-0000-0000-0000-000000000410', 'G410', 'Ingeniería de Software', 'Lenguajes y Sistemas Informáticos', 4),
('22222222-0000-0000-0000-000000000420', 'G420', 'Ingeniería de Computadores', 'Arquitectura y Tecnología de Computadores', 4)
ON CONFLICT (id) DO NOTHING;

-- --------------------------------------------------------
-- Subjects seed data
-- --------------------------------------------------------
INSERT INTO subjects (id, degree_id, code, name, academic_year, semester, ects) VALUES
('33333333-0000-0000-0000-000000000001', '22222222-0000-0000-0000-000000000410', '2000001', 'Fundamentos de Programación', 1, 1, 6),
('33333333-0000-0000-0000-000000000002', '22222222-0000-0000-0000-000000000410', '2000015', 'Bases de Datos', 2, 1, 6),
('33333333-0000-0000-0000-000000000003', '22222222-0000-0000-0000-000000000410', '2000030', 'Sistemas Distribuidos', 3, 2, 6),
('33333333-0000-0000-0000-000000000004', '22222222-0000-0000-0000-000000000410', '2000005', 'Estructura de Datos y Algoritmos', 1, 2, 6),
('33333333-0000-0000-0000-000000000005', '22222222-0000-0000-0000-000000000410', '2000018', 'Ingeniería de Requisitos', 2, 2, 6),
('33333333-0000-0000-0000-000000000006', '22222222-0000-0000-0000-000000000410', '2000022', 'Diseño y Pruebas del Software', 3, 1, 6),
('33333333-0000-0000-0000-000000000007', '22222222-0000-0000-0000-000000000410', '2000035', 'Inteligencia Artificial', 3, 1, 6),
('33333333-0000-0000-0000-000000000008', '22222222-0000-0000-0000-000000000410', '2000041', 'Seguridad en Sistemas Informáticos', 4, 1, 6),
('33333333-0000-0000-0000-000000000009', '22222222-0000-0000-0000-000000000410', '2000048', 'Gestión de Proyectos Software', 4, 2, 6),
('33333333-0000-0000-0000-000000000010', '22222222-0000-0000-0000-000000000420', '2100002', 'Estructura de Computadores', 1, 1, 6),
('33333333-0000-0000-0000-000000000011', '22222222-0000-0000-0000-000000000420', '2100008', 'Sistemas Operativos', 1, 2, 6),
('33333333-0000-0000-0000-000000000012', '22222222-0000-0000-0000-000000000420', '2100014', 'Redes de Computadores', 2, 1, 6),
('33333333-0000-0000-0000-000000000013', '22222222-0000-0000-0000-000000000420', '2100020', 'Arquitectura de Computadores', 2, 2, 6),
('33333333-0000-0000-0000-000000000014', '22222222-0000-0000-0000-000000000420', '2100029', 'Sistemas Empotrados y Tiempo Real', 3, 2, 6),
('33333333-0000-0000-0000-000000000015', '22222222-0000-0000-0000-000000000420', '2100037', 'Computación de Altas Prestaciones', 4, 1, 6)
ON CONFLICT (id) DO NOTHING;

-- --------------------------------------------------------
-- Professors seed data
-- --------------------------------------------------------
INSERT INTO professors (id, name, surname, email, department) VALUES
('44444444-0000-0000-0000-000000000001', 'Nuria', 'Romero Palmas', 'professor1@us.es', 'Arquitectura y Tecnología de Computadores'),
('44444444-0000-0000-0000-000000000002', 'Enrique', 'Peña Díaz', 'professor2@us.es', 'Lenguajes y Sistemas Informáticos'),
('44444444-0000-0000-0000-000000000003', 'Beatriz', 'Santos Guerrero', 'professor3@us.es', 'Lenguajes y Sistemas Informáticos'),
('44444444-0000-0000-0000-000000000004', 'Manuel', 'Lozano Cano', 'professor4@us.es', 'Arquitectura y Tecnología de Computadores'),
('44444444-0000-0000-0000-000000000005', 'Silvia', 'Prieto Méndez', 'professor5@us.es', 'Ciencias de la Computación e Inteligencia Artificial'),
('44444444-0000-0000-0000-000000000006', 'Thomas', 'Müller Weber', 'professor6@us.es', 'Tecnología Electrónica')
ON CONFLICT (id) DO NOTHING;

-- --------------------------------------------------------
-- N:M Relationship: Subject - Professor
-- --------------------------------------------------------
INSERT INTO subject_teacher (professor_id, subject_id) VALUES
('44444444-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000002'), 
('44444444-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000003'),
-- Nuria Romero Palmas (0001) - Ya tiene la 0002, le añadimos Sistemas Operativos y Arquitectura
('44444444-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000011'),
('44444444-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000013'),

-- Enrique Peña Díaz (0002) - Ya tiene la 0003, le añadimos Fundamentos y Estructura de Datos
('44444444-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000001'),
('44444444-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000004'),

-- Beatriz Santos Guerrero (0003) - Asignaturas de Ingeniería del Software
('44444444-0000-0000-0000-000000000003', '33333333-0000-0000-0000-000000000005'),
('44444444-0000-0000-0000-000000000003', '33333333-0000-0000-0000-000000000006'),
('44444444-0000-0000-0000-000000000003', '33333333-0000-0000-0000-000000000009'),

-- Manuel Lozano Cano (0004) - Redes, Seguridad y Altas Prestaciones
('44444444-0000-0000-0000-000000000004', '33333333-0000-0000-0000-000000000008'),
('44444444-0000-0000-0000-000000000004', '33333333-0000-0000-0000-000000000012'),
('44444444-0000-0000-0000-000000000004', '33333333-0000-0000-0000-000000000015'),

-- Silvia Prieto Méndez (0005) - IA y codocencia en Bases de Datos (0002)
('44444444-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000007'),
('44444444-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000002'),

-- Thomas Müller Weber (0006) - Hardware, Empotrados y codocencia en Arquitectura (0013)
('44444444-0000-0000-0000-000000000006', '33333333-0000-0000-0000-000000000010'),
('44444444-0000-0000-0000-000000000006', '33333333-0000-0000-0000-000000000014'),
('44444444-0000-0000-0000-000000000006', '33333333-0000-0000-0000-000000000013')
ON CONFLICT (professor_id, subject_id) DO NOTHING;