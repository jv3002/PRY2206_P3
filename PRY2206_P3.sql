DECLARE

   CURSOR c_morosidad IS
      SELECT
         p.pac_run,
         p.dv_run,
         p.pnombre || ' ' || p.apaterno AS nombre_paciente,
         a.ate_id,
         pa.fecha_venc_pago,
         pa.fecha_pago,
         e.nombre AS especialidad,
         p.fecha_nacimiento
      FROM PAGO_ATENCION pa
      JOIN ATENCION a     ON pa.ate_id = a.ate_id
      JOIN PACIENTE p     ON a.pac_run = p.pac_run
      JOIN ESPECIALIDAD e ON a.esp_id  = e.esp_id
      WHERE pa.fecha_pago > pa.fecha_venc_pago
        AND EXTRACT(YEAR FROM pa.fecha_pago) =
            EXTRACT(YEAR FROM SYSDATE) - 1;

   TYPE t_multas IS VARRAY(7) OF NUMBER;
   v_multas t_multas := t_multas(
      1200, -- Cirugia General / Dermatologia
      1300, -- Ortopedia / Traumatologia
      1700, -- Inmunologia / Otorrinolaringologia
      1900, -- Fisiatria / Medicina Interna
      1100, -- Medicina General
      2000, -- Psiquiatria Adultos
      2300  -- Cirugia Digestiva / Reumatologia
   );


   TYPE r_morosidad IS RECORD (
      pac_run      NUMBER,
      dv_run       VARCHAR2(1),
      nombre_pac   VARCHAR2(50),
      ate_id       NUMBER,
      fec_venc     DATE,
      fec_pago     DATE,
      dias_mora    NUMBER,
      especialidad VARCHAR2(40),
      multa_total  NUMBER
   );

   v_reg r_morosidad;


   v_multa_dia NUMBER;
   v_descuento NUMBER := 0;
   v_edad      NUMBER;
   v_fecha_nac DATE;

BEGIN

   EXECUTE IMMEDIATE 'TRUNCATE TABLE PAGO_MOROSO';

   OPEN c_morosidad;
   LOOP
      FETCH c_morosidad INTO
         v_reg.pac_run,
         v_reg.dv_run,
         v_reg.nombre_pac,
         v_reg.ate_id,
         v_reg.fec_venc,
         v_reg.fec_pago,
         v_reg.especialidad,
         v_fecha_nac;

      EXIT WHEN c_morosidad%NOTFOUND;


      v_reg.dias_mora := v_reg.fec_pago - v_reg.fec_venc;


      v_edad := TRUNC(MONTHS_BETWEEN(SYSDATE, v_fecha_nac) / 12);


      IF v_reg.especialidad IN ('Cirugia General','Dermatologia') THEN
         v_multa_dia := v_multas(1);
      ELSIF v_reg.especialidad IN ('Ortopedia','Traumatologia') THEN
         v_multa_dia := v_multas(2);
      ELSIF v_reg.especialidad IN ('Inmunologia','Otorrinolaringologia') THEN
         v_multa_dia := v_multas(3);
      ELSIF v_reg.especialidad IN ('Fisiatria','Medicina Interna') THEN
         v_multa_dia := v_multas(4);
      ELSIF v_reg.especialidad = 'Medicina General' THEN
         v_multa_dia := v_multas(5);
      ELSIF v_reg.especialidad = 'Psiquiatria Adultos' THEN
         v_multa_dia := v_multas(6);
      ELSE
         v_multa_dia := v_multas(7);
      END IF;


      BEGIN
         SELECT porcentaje_descto
         INTO v_descuento
         FROM PORC_DESCTO_3RA_EDAD
         WHERE v_edad BETWEEN anno_ini AND anno_ter;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            v_descuento := 0;
      END;


      v_reg.multa_total :=
         (v_reg.dias_mora * v_multa_dia) *
         (1 - v_descuento / 100);

  
      INSERT INTO PAGO_MOROSO VALUES (
         v_reg.pac_run,
         v_reg.dv_run,
         v_reg.nombre_pac,
         v_reg.ate_id,
         v_reg.fec_venc,
         v_reg.fec_pago,
         v_reg.dias_mora,
         v_reg.especialidad,
         v_reg.multa_total
      );

   END LOOP;

   CLOSE c_morosidad;
END;
/