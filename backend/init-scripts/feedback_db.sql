
CREATE TABLE IF NOT EXISTS reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_id UUID NOT NULL,
    subject_id UUID NOT NULL,
    student_grade SMALLINT NOT NULL CHECK (student_grade BETWEEN 1 AND 10),
    general_rating SMALLINT NOT NULL CHECK (general_rating BETWEEN 0 AND 5),
    difficulty_rating SMALLINT NOT NULL CHECK (difficulty_rating BETWEEN 0 AND 5),
    teaching_rating SMALLINT NOT NULL CHECK (teaching_rating BETWEEN 0 AND 5),
    comments TEXT NOT NULL,
    is_anonymous BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_student_subject UNIQUE (student_id, subject_id)
);


CREATE INDEX IF NOT EXISTS idx_student_reviews ON reviews (student_id);
CREATE INDEX IF NOT EXISTS idx_subject_reviews ON reviews (subject_id);


CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_reviews_updated_at
    BEFORE UPDATE ON reviews
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- --------------------------------------------------------
-- Reviews seed data (logical FK reference via static UUIDs)
-- --------------------------------------------------------
INSERT INTO reviews (id, student_id, subject_id, student_grade, general_rating, difficulty_rating, teaching_rating, comments, is_anonymous) VALUES
('55555555-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000002', 9, 5, 3, 5, 'Muy buena asignatura en la que quedan excelentemente explicados los modelos de bases de datos relacionales', FALSE),
('55555555-0000-0000-0000-000000000002', '11111111-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000003', 8, 4, 4, 4, 'Comentario de prueba completado', FALSE);
-- Asignatura 0001: Fundamentos de Programación
('55555555-0000-0000-0000-000000000003', '11111111-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000001', 8, 5, 3, 5, 'Ideal para empezar desde cero. Los boletines de ejercicios en C ayudan muchísimo a coger soltura antes del examen práctico.', FALSE),
('55555555-0000-0000-0000-000000000004', '11111111-0000-0000-0000-000000000006', '33333333-0000-0000-0000-000000000001', 6, 4, 4, 4, 'Si no has programado nunca cuesta al principio con los punteros, pero el profesor resuelve todas las dudas en laboratorio.', TRUE),

-- Asignatura 0002: Bases de Datos
('55555555-0000-0000-0000-000000000005', '11111111-0000-0000-0000-000000000007', '33333333-0000-0000-0000-000000000002', 9, 5, 3, 5, 'De las asignaturas más útiles de la carrera. El proyecto de diseño entidad-relación y SQL te prepara muy bien para backend.', FALSE),
('55555555-0000-0000-0000-000000000006', '11111111-0000-0000-0000-000000000008', '33333333-0000-0000-0000-000000000002', 7, 4, 3, 4, 'Teoría muy clara y exámenes justos. Conviene llevar al día las consultas complejas y los triggers.', FALSE),

-- Asignatura 0003: Sistemas Distribuidos
('55555555-0000-0000-0000-000000000007', '11111111-0000-0000-0000-000000000009', '33333333-0000-0000-0000-000000000003', 7, 4, 5, 4, 'Asignatura exigente con bastante carga de trabajo en las prácticas de concurrencia y paso de mensajes, pero se aprende muchísimo.', TRUE),

-- Asignatura 0004: Estructura de Datos y Algoritmos
('55555555-0000-0000-0000-000000000008', '11111111-0000-0000-0000-000000000010', '33333333-0000-0000-0000-000000000004', 8, 5, 4, 5, 'Fundamental para entrevistas técnicas. Los árboles binarios y grafos están explicados con ejemplos muy visuales.', FALSE),
('55555555-0000-0000-0000-000000000009', '11111111-0000-0000-0000-000000000011', '33333333-0000-0000-0000-000000000004', 5, 3, 5, 4, 'El examen final aprieta bastante con la complejidad algorítmica. Recomiendo empezar las prácticas la primera semana.', TRUE),

-- Asignatura 0005: Ingeniería de Requisitos
('55555555-0000-0000-0000-000000000010', '11111111-0000-0000-0000-000000000012', '33333333-0000-0000-0000-000000000005', 9, 4, 2, 4, 'Muy enfocada al trabajo en equipo y documentación real con clientes ficticios. No es difícil si llevas el proyecto al día.', FALSE),
('55555555-0000-0000-0000-000000000011', '11111111-0000-0000-0000-000000000001', '33333333-0000-0000-0000-000000000005', 8, 4, 2, 5, 'La profesora da muy buen feedback en cada entrega de casos de uso e historias de usuario.', FALSE),

-- Asignatura 0006: Diseño y Pruebas del Software
('55555555-0000-0000-0000-000000000012', '11111111-0000-0000-0000-000000000013', '33333333-0000-0000-0000-000000000006', 8, 5, 3, 5, 'Aprendes patrones de diseño y testing automatizado con JUnit que luego usas en todas las asignaturas de tercero y cuarto.', FALSE),
('55555555-0000-0000-0000-000000000013', '11111111-0000-0000-0000-000000000014', '33333333-0000-0000-0000-000000000006', 7, 4, 3, 4, 'Bastante práctica y amena. El proyecto en grupo requiere coordinación pero se saca buena nota.', TRUE),

-- Asignatura 0007: Inteligencia Artificial
('55555555-0000-0000-0000-000000000014', '11111111-0000-0000-0000-000000000015', '33333333-0000-0000-0000-000000000007', 9, 5, 4, 5, 'De mis favoritas. Cubre desde búsqueda heurística hasta aprendizaje automático clásico con prácticas en Python muy entretenidas.', FALSE),
('55555555-0000-0000-0000-000000000015', '11111111-0000-0000-0000-000000000002', '33333333-0000-0000-0000-000000000007', 8, 5, 3, 5, 'Silvia explica de maravilla la parte matemática de los algoritmos y las diapositivas son oro puro para estudiar.', FALSE),

-- Asignatura 0008: Seguridad en Sistemas Informáticos
('55555555-0000-0000-0000-000000000016', '11111111-0000-0000-0000-000000000016', '33333333-0000-0000-0000-000000000008', 9, 5, 3, 5, 'Los laboratorios de criptografía y auditoría de vulnerabilidades web son súper dinámicos y prácticos.', FALSE),

-- Asignatura 0009: Gestión de Proyectos Software
('55555555-0000-0000-0000-000000000017', '11111111-0000-0000-0000-000000000017', '33333333-0000-0000-0000-000000000009', 8, 4, 2, 4, 'Muy útil para entender metodologías ágiles, estimación de costes y gestión de riesgos antes de salir a prácticas de empresa.', TRUE),

-- Asignatura 0010: Estructura de Computadores
('55555555-0000-0000-0000-000000000018', '11111111-0000-0000-0000-000000000018', '33333333-0000-0000-0000-000000000010', 6, 3, 4, 4, 'Ensamblador y diseño de circuitos combinacionales requieren echarle horas en el simulador, pero el profesor ayuda mucho.', FALSE),
('55555555-0000-0000-0000-000000000019', '11111111-0000-0000-0000-000000000019', '33333333-0000-0000-0000-000000000010', 4, 3, 5, 3, 'Se me hizo bastante bola la parte de ruta de datos y microprogramación. Hay que ir a tutorías desde el principio.', TRUE),

-- Asignatura 0011: Sistemas Operativos
('55555555-0000-0000-0000-000000000020', '11111111-0000-0000-0000-000000000020', '33333333-0000-0000-0000-000000000011', 7, 4, 5, 5, 'Dura pero imprescindible. Programar hilos, semáforos y gestión de memoria en Linux te da una base brutal.', FALSE),
('55555555-0000-0000-0000-000000000021', '11111111-0000-0000-0000-000000000021', '33333333-0000-0000-0000-000000000011', 8, 5, 4, 5, 'Great course! The labs on processes and concurrency in POSIX are challenging but very well structured.', FALSE),

-- Asignatura 0012: Redes de Computadores
('55555555-0000-0000-0000-000000000022', '11111111-0000-0000-0000-000000000022', '33333333-0000-0000-0000-000000000012', 8, 4, 3, 4, 'Las prácticas con Wireshark y configuración de routers hacen que entiendas de verdad cómo funciona TCP/IP.', FALSE),
('55555555-0000-0000-0000-000000000023', '11111111-0000-0000-0000-000000000005', '33333333-0000-0000-0000-000000000012', 7, 4, 3, 4, 'Temario extenso en la parte de capa de enlace y enrutamiento, pero los cuestionarios de clase ayudan a llevarlo al día.', TRUE),

-- Asignatura 0013: Arquitectura de Computadores
('55555555-0000-0000-0000-000000000024', '11111111-0000-0000-0000-000000000023', '33333333-0000-0000-0000-000000000013', 9, 5, 4, 5, 'Muy interesante todo lo relacionado con segmentación, predicción de saltos y jerarquía de memoria caché.', FALSE),

-- Asignatura 0014: Sistemas Empotrados y Tiempo Real
('55555555-0000-0000-0000-000000000025', '11111111-0000-0000-0000-000000000024', '33333333-0000-0000-0000-000000000014', 8, 5, 3, 5, 'Trabajar directamente sobre microcontroladores y programar interrupciones en tiempo real es una pasada.', FALSE),
('55555555-0000-0000-0000-000000000026', '11111111-0000-0000-0000-000000000007', '33333333-0000-0000-0000-000000000014', 7, 4, 4, 4, 'Requiere paciencia depurando hardware en el laboratorio, pero el profesor está muy encima ayudando.', TRUE),

-- Asignatura 0015: Computación de Altas Prestaciones
('55555555-0000-0000-0000-000000000027', '11111111-0000-0000-0000-000000000009', '33333333-0000-0000-0000-000000000015', 9, 5, 4, 5, 'Programación paralela con OpenMP, MPI y CUDA. Muy recomendable si te interesa el rendimiento y la supercomputación.', FALSE);
ON CONFLICT (id) DO NOTHING;