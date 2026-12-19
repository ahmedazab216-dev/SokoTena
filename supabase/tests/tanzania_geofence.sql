-- Run in a disposable database after applying the Tanzania geofence migration.
DO $tests$
BEGIN
  IF NOT private.is_tanzania_coordinate(39.2083, -6.7924) THEN
    RAISE EXCEPTION 'Dar es Salaam should be inside Tanzania';
  END IF;
  IF NOT private.is_tanzania_coordinate(35.751, -6.163) THEN
    RAISE EXCEPTION 'Dodoma should be inside Tanzania';
  END IF;
  IF NOT private.is_tanzania_coordinate(39.2026, -6.1659) THEN
    RAISE EXCEPTION 'Zanzibar should be inside Tanzania';
  END IF;
  IF NOT private.is_tanzania_coordinate(39.75, -5.05) THEN
    RAISE EXCEPTION 'Pemba should be inside Tanzania';
  END IF;
  IF private.is_tanzania_coordinate(36.8172, -1.2864) THEN
    RAISE EXCEPTION 'Nairobi must be outside Tanzania';
  END IF;
  IF private.is_tanzania_coordinate(39.6682, -4.0435) THEN
    RAISE EXCEPTION 'Mombasa must be outside Tanzania';
  END IF;
  IF private.is_tanzania_coordinate(32.5825, 0.3476) THEN
    RAISE EXCEPTION 'Kampala must be outside Tanzania';
  END IF;
  IF private.is_tanzania_coordinate(41.0, -6.0) THEN
    RAISE EXCEPTION 'Indian Ocean point must be outside Tanzania';
  END IF;
END;
$tests$;
