WITH base AS (
  SELECT
    customer_id,
    -- rótulo real (1 = está na lista de autoexclusão)
    flag_autoexclusao_ludopatia,
    -- regras já populadas na tabela
    COALESCE(regra_1,0) AS regra_1,
    COALESCE(regra_2,0) AS regra_2,
    COALESCE(regra_3,0) AS regra_3
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
),
score AS (
  SELECT
    b.*,
    -- predição binária do modelo (acende se qualquer regra = 1)
    CASE WHEN (b.regra_1 + b.regra_2 + b.regra_3) > 0 THEN 1 ELSE 0 END AS y_pred,

    -- probabilidade prevista p̂: média dos “scores” das regras acionadas {100 (r1), 93 (r2), 100 (r3)}
    CASE
      WHEN (b.regra_1 + b.regra_2 + b.regra_3) = 0 THEN 0.0
      ELSE (
        (b.regra_1*100 + b.regra_2*93 + b.regra_3*100)::DECIMAL
        / NULLIF((b.regra_1 + b.regra_2 + b.regra_3),0)
      ) / 100.0
    END AS p_hat
  FROM base b
),
matriz AS (
  SELECT
    SUM(CASE WHEN y_pred = 1 AND flag_autoexclusao_ludopatia = 1 THEN 1 ELSE 0 END) AS tp,
    SUM(CASE WHEN y_pred = 1 AND flag_autoexclusao_ludopatia = 0 THEN 1 ELSE 0 END) AS fp,
    SUM(CASE WHEN y_pred = 0 AND flag_autoexclusao_ludopatia = 1 THEN 1 ELSE 0 END) AS fn,
    SUM(CASE WHEN y_pred = 0 AND flag_autoexclusao_ludopatia = 0 THEN 1 ELSE 0 END) AS tn
  FROM score
),
metrics AS (
  SELECT
    tp, fp, fn, tn,
    ROUND(100.0 * tp / NULLIF(tp + fp,0), 2) AS precision,                   -- % dos positivos previstos que eram reais
    ROUND(100.0 * tp / NULLIF(tp + fn,0), 2) AS recall,                      -- % dos reais positivos que o modelo achou
    ROUND(100.0 * (2.0 * tp) / NULLIF((2.0 * tp) + fp + fn,0), 2) AS f1      -- harmônica de precision e recall
  FROM matriz
),
erro AS (
  SELECT
    ROUND(AVG(ABS(p_hat - flag_autoexclusao_ludopatia)), 6) AS mae,          -- erro médio absoluto da probabilidade
    ROUND(SQRT(AVG(POWER(p_hat - flag_autoexclusao_ludopatia, 2))), 6) AS rmse
  FROM score
)
SELECT 
  m.tp, m.fp, m.fn, m.tn,
  m.precision, m.recall, m.f1,
  e.mae, e.rmse
FROM metrics m
CROSS JOIN erro e;

