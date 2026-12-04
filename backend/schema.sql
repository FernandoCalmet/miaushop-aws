-- Bloqueo para que dos instancias del backend no carguen el esquema a la vez
SELECT GET_LOCK('miaushop_schema', 120);
CREATE TABLE IF NOT EXISTS productos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  descripcion VARCHAR(255) NOT NULL,
  precio DECIMAL(8,2) NOT NULL,
  icono VARCHAR(8) NOT NULL
);
CREATE TABLE IF NOT EXISTS contactos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(100), email VARCHAR(150), mensaje TEXT,
  creado TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO productos (nombre,descripcion,precio,icono)
SELECT * FROM (
 SELECT 'Rascador torre','Sisal natural, 3 alturas y refugio.',39.90,'🪵' UNION ALL
 SELECT 'Pack ratones','6 juguetes con catnip.',9.90,'🐭' UNION ALL
 SELECT 'Cama nube','Suave, lavable y antideslizante.',24.90,'🛏️' UNION ALL
 SELECT 'Comida premium','Salmón y pollo, sin cereales.',18.50,'🐟' UNION ALL
 SELECT 'Caña con plumas','Diversión garantizada.',6.90,'🎣' UNION ALL
 SELECT 'Transportín','Seguro y homologado para viajes.',29.90,'🧺'
) t WHERE NOT EXISTS (SELECT 1 FROM productos);
SELECT RELEASE_LOCK('miaushop_schema');
