WITH base AS (
  SELECT
    customer_id,
    COALESCE(flag_autoexclusao_ludopatia, 0)                         AS y_true,         -- 1 = pediu autoexclusão
    casino_variabilidade_quantidade_apostas                          AS var_qty_casino,
    casino_tamanho_media_aposta                                      AS avg_bet_casino,
    trajetoria_valor_apostado_casino                                 AS traj_casino,
    sportsbooks_variabilidade_quantidade_apostas                     AS var_qty_sb,
    casino_media_quantidade_apostas_por_dia_ativo                    AS avg_bets_per_active_day
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
),

regras_raw AS (
  SELECT
    b.*,

    /* Regra 1 */
    CASE
      WHEN b.var_qty_casino > 267
       AND b.var_qty_casino <= 4394
       AND b.avg_bet_casino >= 0.87
       AND b.traj_casino IN ('stable','increasing')
      THEN 1 ELSE 0 END AS regra_1,

    /* Regra 2 */
    CASE
      WHEN b.var_qty_casino <= 267
       AND b.var_qty_sb > 11.5
       AND b.avg_bets_per_active_day > 1.16
      THEN 1 ELSE 0 END AS regra_2,

    /* Regra 3 */
    CASE
      WHEN b.avg_bet_casino > 0.87
       AND b.var_qty_casino > 4394
      THEN 1 ELSE 0 END AS regra_3
  FROM base b
),

pred AS (
  SELECT
    r.*,
    /* y_pred: 1 se qualquer regra acende */
    CASE WHEN (r.regra_1 + r.regra_2 + r.regra_3) > 0 THEN 1 ELSE 0 END AS y_pred,

    /* p_hat: média dos scores das regras acionadas (R1=100, R2=93, R3=100) em [0..1] */
    CASE
      WHEN (r.regra_1 + r.regra_2 + r.regra_3) = 0 THEN 0.0
      ELSE (
        (r.regra_1*100 + r.regra_2*93 + r.regra_3*100)::DECIMAL
        / NULLIF((r.regra_1 + r.regra_2 + r.regra_3),0)
      ) / 100.0
    END AS p_hat
  FROM regras_raw r
),

conf AS (
  SELECT
    SUM(CASE WHEN y_pred = 1 AND y_true = 1 THEN 1 ELSE 0 END) AS tp,
    SUM(CASE WHEN y_pred = 1 AND y_true = 0 THEN 1 ELSE 0 END) AS fp,
    SUM(CASE WHEN y_pred = 0 AND y_true = 1 THEN 1 ELSE 0 END) AS fn,
    SUM(CASE WHEN y_pred = 0 AND y_true = 0 THEN 1 ELSE 0 END) AS tn,
    COUNT(*)                                                    AS total
  FROM pred
),

metricas AS (
  SELECT
    tp, fp, fn, tn, total,
    ROUND(tp::DECIMAL / NULLIF(tp + fn, 0), 3)                        AS recall,          -- sensibilidade
    ROUND(tp::DECIMAL / NULLIF(tp + fp, 0), 3)                        AS precision,       -- precisão
    ROUND(tn::DECIMAL / NULLIF(tn + fp, 0), 3)                        AS especificidade,  -- especificidade
    ROUND((tp + tn)::DECIMAL / NULLIF(total, 0), 3)                   AS acuracia,        -- acurácia
    ROUND(
      2 * (
        (tp::DECIMAL / NULLIF(tp + fp, 0)) * (tp::DECIMAL / NULLIF(tp + fn, 0))
      ) / NULLIF(
        (tp::DECIMAL / NULLIF(tp + fp, 0)) + (tp::DECIMAL / NULLIF(tp + fn, 0)), 0
      )
    , 3)                                                              AS f1_score         -- F1
  FROM conf
),

-- (opcional) contadores por regra para conferência
regras_contagem AS (
  SELECT
    SUM(regra_1) AS n_regra_1,
    SUM(regra_2) AS n_regra_2,
    SUM(regra_3) AS n_regra_3,
    SUM(CASE WHEN (regra_1+regra_2+regra_3)>0 THEN 1 ELSE 0 END) AS n_pred_positivos,
    SUM(y_true) AS n_reais_positivos
  FROM pred
)

SELECT
  m.tp, m.fp, m.fn, m.tn, m.total,
  m.recall, m.precision, m.especificidade, m.acuracia, m.f1_score,
  r.n_regra_1, r.n_regra_2, r.n_regra_3, r.n_pred_positivos, r.n_reais_positivos
FROM metricas m
CROSS JOIN regras_contagem r;

