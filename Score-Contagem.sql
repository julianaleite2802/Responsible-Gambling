WITH base AS (
  SELECT
    casino_variabilidade_quantidade_apostas,
    casino_tamanho_media_aposta,
    trajetoria_valor_apostado_casino,
    sportsbooks_variabilidade_quantidade_apostas,
    casino_media_quantidade_apostas_por_dia_ativo,

    -- Regra 1
    CASE
      WHEN casino_variabilidade_quantidade_apostas > 267
           AND casino_variabilidade_quantidade_apostas <= 4394
           AND casino_tamanho_media_aposta >= 0.87
           AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
      THEN 1 ELSE 0
    END AS regra_1,

    -- Regra 2
    CASE
      WHEN casino_variabilidade_quantidade_apostas <= 267
           AND sportsbooks_variabilidade_quantidade_apostas > 11.5
           AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
      THEN 1 ELSE 0
    END AS regra_2,

    -- Regra 3
    CASE
      WHEN casino_tamanho_media_aposta > 0.87
           AND casino_variabilidade_quantidade_apostas > 4394
      THEN 1 ELSE 0
    END AS regra_3
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
)
SELECT
  *,
  (regra_1 + regra_2 + regra_3) AS regras_ativas,

  CASE
    WHEN (regra_1 + regra_2 + regra_3) = 0 THEN 0
    ELSE ROUND(
      (
        regra_1 * 100 +
        regra_2 * 93 +
        regra_3 * 100
      ) / NULLIF((regra_1 + regra_2 + regra_3)::numeric, 0),
      2
    )
  END AS score_predisposicao
FROM base;


/*WITH base AS (
  SELECT
    casino_variabilidade_quantidade_apostas,
    casino_tamanho_media_aposta,
    trajetoria_valor_apostado_casino,
    sportsbooks_variabilidade_quantidade_apostas,
    casino_media_quantidade_apostas_por_dia_ativo,

    -- Regra 1
    CASE
      WHEN casino_variabilidade_quantidade_apostas > 267
           AND casino_variabilidade_quantidade_apostas <= 4394
           AND casino_tamanho_media_aposta >= 0.87
           AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable','increasing')
      THEN 1 ELSE 0
    END AS regra_1,

    -- Regra 2
    CASE
      WHEN casino_variabilidade_quantidade_apostas <= 267
           AND sportsbooks_variabilidade_quantidade_apostas > 11.5
           AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
      THEN 1 ELSE 0
    END AS regra_2,

    -- Regra 3
    CASE
      WHEN casino_tamanho_media_aposta > 0.87
           AND casino_variabilidade_quantidade_apostas > 4394
      THEN 1 ELSE 0
    END AS regra_3
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel_atual
),
scored AS (
  SELECT
    *,
    (regra_1 + regra_2 + regra_3) AS regras_ativas,
    CASE
      WHEN (regra_1 + regra_2 + regra_3) = 0 THEN 0
      ELSE ROUND(
        (regra_1 * 100 + regra_2 * 93 + regra_3 * 100)
        / NULLIF((regra_1 + regra_2 + regra_3)::numeric, 0),
        2
      )
    END AS score_predisposicao
  FROM base
),
combos AS (
  SELECT
    regra_1, regra_2, regra_3,
    (regra_1*4 + regra_2*2 + regra_3*1) AS combo_id,
    CASE
      WHEN regra_1=0 AND regra_2=0 AND regra_3=0 THEN 'Nenhuma'
      ELSE REGEXP_REPLACE(
        (CASE WHEN regra_1=1 THEN 'Regra 1, ' ELSE '' END) ||
        (CASE WHEN regra_2=1 THEN 'Regra 2, ' ELSE '' END) ||
        (CASE WHEN regra_3=1 THEN 'Regra 3, ' ELSE '' END),
        ', $',''
      )
    END AS combo_label,
    score_predisposicao
  FROM scored
)
SELECT
  combo_id,
  combo_label,
  regra_1, regra_2, regra_3,
  COUNT(*)                                   AS qtd_pessoas,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_total,
  ROUND(AVG(score_predisposicao), 2)         AS score_medio
FROM combos
GROUP BY combo_id, combo_label, regra_1, regra_2, regra_3
ORDER BY combo_id DESC;*/

