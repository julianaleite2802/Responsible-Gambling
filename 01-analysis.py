import os
from redshift_connector import connect
import pandas as pd
import numpy as np
import re

# Carregar dados
df = pd.read_excel('../01-data/01-raw/Lista de Usuários - Bloqueio_Exclusão por Ludopatia _ CS Betnacional.xlsx')

# Criar coluna com CPF original (backup) ANTES de qualquer processamento
df['CPF_original'] = df['CPF']

# EXCLUIR registro específico (CPF inválido identificado manualmente)
cpf_para_excluir = '080826363635'
registros_antes = len(df)
df = df[df['CPF'].astype(str) != cpf_para_excluir].copy()
registros_depois = len(df)

if registros_antes != registros_depois:
    print(f"⚠️  CPF {cpf_para_excluir} excluído do dataset")
    print(f"   Registros antes: {registros_antes} | depois: {registros_depois}\n")

# Função de padronização de CPF
def padronizar_cpf(cpf):
    """
    Padroniza CPF para 11 dígitos numéricos.
    
    Regras:
    - Remove todos os caracteres não-numéricos
    - < 11 dígitos: preenche com zeros à esquerda
    - > 11 dígitos: pega os últimos 11 dígitos
    - = 11 dígitos: mantém como está
    """
    if pd.isna(cpf):
        return None
    
    # Converter para string e extrair apenas dígitos
    apenas_digitos = re.sub(r'[^0-9]', '', str(cpf))
    
    # Se não houver dígitos, retornar None
    if not apenas_digitos:
        return None
    
    # Ajustar para 11 dígitos
    if len(apenas_digitos) < 11:
        # Preencher com zeros à esquerda
        cpf_padronizado = apenas_digitos.zfill(11)
    elif len(apenas_digitos) > 11:
        # Pegar os últimos 11 dígitos
        cpf_padronizado = apenas_digitos[-11:]
    else:
        # Já tem 11 dígitos
        cpf_padronizado = apenas_digitos
    
    return cpf_padronizado

# Aplicar padronização

df['CPF_padronizado'] = df['CPF'].apply(padronizar_cpf)

# Encontrar CPFs duplicados

df['CPF_padronizado']\
    .value_counts()\
    .reset_index()\
    .query('count > 1')

df['CPF_padronizado']\
    .value_counts()\
    .reset_index()\
    .query('count > 1')\
    .sum()  

# Removendo CPFs duplicados

df = df.drop_duplicates(subset=['CPF_padronizado'])

# Salvando os dados dos CPFs padronizados

df.to_csv('../01-data/02-trusted/cpfs_padronizados.csv', index=False)