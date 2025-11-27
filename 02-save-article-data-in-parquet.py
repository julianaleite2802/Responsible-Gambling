import pandas as pd
import numpy as np

# Dados baseado no artigo
df_artigo = pd.read_csv('../01-data/01-raw/tbl_jogo_responsavel_202510300802.csv')

# Garantir que CPF seja tratado como string
df_artigo['cpf'] = df_artigo['cpf'].astype(str)

df_artigo.to_parquet('../01-data/02-trusted/tbl_jogo_responsavel_202510300802.parquet')