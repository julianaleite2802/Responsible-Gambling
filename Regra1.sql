--select * from nsx_data_analytics.tmp_fk.tbl_jogo_responsavel

--select customer_id, cpf, casino_variabilidade_quantidade_apostas, casino_valor_apostado, trajetoria_valor_apostado_casino   from nsx_data_analytics.tmp_fk.tbl_jogo_responsavel




/*Regra de risco 1:

- variabilidade na quantidade de apostas (> 267 apostas e ≤ 4394 apostas) em cassinos.
- valor médio de apostas em cassinos ≥ 0,87 centavos.
- trajetória de valor apostado em cassinos: não houve diminuição do valor que ele apostava antes.

Com base nos comportamentos descritos acima, se o usuário apresentar esses comportamentos,
podemos inferir que 100% deles pediriam exclusão da plataforma.*/

select
customer_id ,
  casino_variabilidade_quantidade_apostas,
  casino_tamanho_media_aposta,
  trajetoria_valor_apostado_casino,
  CASE
    WHEN casino_variabilidade_quantidade_apostas > 267
         AND casino_variabilidade_quantidade_apostas <= 4394
         AND casino_tamanho_media_aposta >= 0.87
         AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable', 'increasing')
    THEN 1 ELSE 0
  END AS regra_1
FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel;

/*SELECT 
  COUNT(*) AS total_regra_1
FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
WHERE 
  casino_variabilidade_quantidade_apostas > 267
  AND casino_variabilidade_quantidade_apostas <= 4394
  AND casino_tamanho_media_aposta >= 0.87
  AND LOWER(TRIM(trajetoria_valor_apostado_casino)) IN ('stable', 'increasing');*/


