SELECT
  casino_variabilidade_quantidade_apostas,
  casino_valor_apostado,
  trajetoria_valor_apostado_casino,
  sportsbooks_variabilidade_quantidade_apostas,
  casino_media_quantidade_apostas_por_dia_ativo,

  -- Regras individuais
  CASE
    WHEN casino_variabilidade_quantidade_apostas > 267
         AND casino_variabilidade_quantidade_apostas <= 4394
         AND casino_valor_apostado >= 0.87
         AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
    THEN 1 ELSE 0
  END AS regra_1,

  CASE
    WHEN casino_variabilidade_quantidade_apostas <= 267
         AND sportsbooks_variabilidade_quantidade_apostas > 11.5
         AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
    THEN 1 ELSE 0
  END AS regra_2,

  CASE
    WHEN casino_valor_apostado > 0.87
         AND casino_variabilidade_quantidade_apostas > 4394
    THEN 1 ELSE 0
  END AS regra_3,

  -- Cálculo do score total (0 a 100)
  CASE
    WHEN 
      (
        (CASE WHEN casino_variabilidade_quantidade_apostas > 267
                   AND casino_variabilidade_quantidade_apostas <= 4394
                   AND casino_valor_apostado >= 0.87
                   AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
              THEN 1 ELSE 0 END)
        +
        (CASE WHEN casino_variabilidade_quantidade_apostas <= 267
                   AND sportsbooks_variabilidade_quantidade_apostas > 11.5
                   AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
              THEN 1 ELSE 0 END)
        +
        (CASE WHEN casino_valor_apostado > 0.87
                   AND casino_variabilidade_quantidade_apostas > 4394
              THEN 1 ELSE 0 END)
      ) = 0
      THEN 0
    ELSE ROUND((
        (CASE WHEN casino_variabilidade_quantidade_apostas > 267
                   AND casino_variabilidade_quantidade_apostas <= 4394
                   AND casino_valor_apostado >= 0.87
                   AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
              THEN 100 ELSE 0 END)
        +
        (CASE WHEN casino_variabilidade_quantidade_apostas <= 267
                   AND sportsbooks_variabilidade_quantidade_apostas > 11.5
                   AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
              THEN 93 ELSE 0 END)
        +
        (CASE WHEN casino_valor_apostado > 0.87
                   AND casino_variabilidade_quantidade_apostas > 4394
              THEN 100 ELSE 0 END)
      ) / 
      (
        (CASE WHEN casino_variabilidade_quantidade_apostas > 267
                   AND casino_variabilidade_quantidade_apostas <= 4394
                   AND casino_valor_apostado >= 0.87
                   AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
              THEN 1 ELSE 0 END)
        +
        (CASE WHEN casino_variabilidade_quantidade_apostas <= 267
                   AND sportsbooks_variabilidade_quantidade_apostas > 11.5
                   AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
              THEN 1 ELSE 0 END)
        +
        (CASE WHEN casino_valor_apostado > 0.87
                   AND casino_variabilidade_quantidade_apostas > 4394
              THEN 1 ELSE 0 END)
      ), 2)
  END AS score_predisposicao

FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel;
