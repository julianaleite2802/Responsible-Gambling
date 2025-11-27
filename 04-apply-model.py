import os
from redshift_connector import connect
import pandas as pd
import numpy as np
import re
from scipy import stats
from sklearn.model_selection import train_test_split, StratifiedKFold
from sklearn.metrics import confusion_matrix
from sklearn.preprocessing import KBinsDiscretizer
from sklearn.tree import DecisionTreeClassifier, _tree

# Dados baseado no artigo

df_artigo = pd.read_csv('../01-data/02-trusted/amostra_para_modelo_jogo_responsavel.csv')

#---- Separando as variáveis a serem utilizadas no modelo

cols_to_keep = [
    'customer_id',
    'numero_produtos_jogados',
    'trajetoria_dias_ativos_overall',
    'sportsbooks_quantidade_apostas',
    'sportsbooks_media_quantidade_apostas_por_dia_ativo',
    'sportsbooks_valor_apostado',
    'sportsbooks_tamanho_media_aposta',
    'sportsbooks_variabilidade_quantidade_apostas',
    'sportsbooks_variabilidade_valor_apostado',
    'sportsbooks_proporcao_contagem_aposta_fds',
    'sportsbooks_valor_apostado_entre_fds_dia_semana',
    'trajetoria_apostas_sportsbooks',
    'trajetoria_valor_apostado_sportsbooks',
    'sportsbooks_dias_ativos_31d',
    'casino_quantidade_apostas',
    'casino_media_quantidade_apostas_por_dia_ativo',
    'casino_valor_apostado',
    'casino_tamanho_media_aposta',
    'casino_variabilidade_quantidade_apostas',
    'casino_variabilidade_valor_apostado',
    'casino_proporcao_contagem_aposta_fds',
    'casino_valor_apostado_entre_fds_dia_semana',
    'trajetoria_apostas_casino',
    'trajetoria_valor_apostado_casino',
    'casino_dias_ativos_31d',
    'idade',
    'gender',
    'dias_entre_registro_primeiro_deposito',
    'dias_ativos_entre_registro_e_deposito',
    'most_frequent_game', 
    'flag_autoexclusao_ludopatia'
    ]

df = df_artigo[cols_to_keep]

"""
Reproduce Braverman et al. (2013) early-identification workflow with your dataset.
Assumptions
- Your dataframe has 3,154 rows (1,577 RG=1, 1,577 RG=0)
- Target column is named 'is_rg' (1 = RG/target, 0 = control)
- You have the same 23 variables (use your actual column names below)

Notes
- The original paper used CHAID with 10-fold CV, a 75/25 train/validation split,
  univariate filtering at p<0.01, and pruning highly redundant predictors
  (|rho|>0.85 for continuous; >90% overlap for categoricals).
- Python CHAID package: https://pypi.org/project/CHAID/
  Install with: pip install CHAID
- If CHAID isn't available, this script falls back to a DecisionTreeClassifier
  (entropy) as an approximation for demo purposes.

Edit the SECTION: USER CONFIG to map columns.
"""


# Try to import CHAID
try:
    from CHAID import Tree as CHAIDTree
    CHAID_AVAILABLE = True
except Exception:
    CHAID_AVAILABLE = False

# Required: set the target column name
TARGET_COL = 'flag_autoexclusao_ludopatia'  # 1 for RG/target, 0 for control

# Provide the list of your 23 variables here (strings). You can infer automatically
# but being explicit is safer/reproducible.

PREDICTOR_COLS = [col for col in df.columns if col not in ['customer_id', 'flag_autoexclusao_ludopatia']]

# Any columns known categorical (object/string or discrete label)
CATEGORICAL_COLS = [
    'gender', 'most_frequent_game', 'trajetoria_dias_ativos_overall',
     'trajetoria_apostas_sportsbooks',
      'trajetoria_valor_apostado_sportsbooks',
       'trajetoria_apostas_casino',
        'trajetoria_valor_apostado_casino'
]

# Binning for CHAID expects categorical; we'll bin continuous into quantiles
# (paper lets CHAID merge; here we pre-bin to be explicit). Adjust as needed.
N_BINS = 5

# Random state for reproducibility
RNG = 42

############################
# VALIDATIONS
############################
if df.empty:
    raise ValueError("Please load your dataset into df before running.")

if TARGET_COL not in df.columns:
    raise ValueError(f"Target column {TARGET_COL!r} not in dataframe.")

if len(PREDICTOR_COLS) == 0:
    raise ValueError("Populate PREDICTOR_COLS with your 23 variables.")

# Keep only target + predictors, drop rows with missing target
df = df[[TARGET_COL] + PREDICTOR_COLS].copy()
df = df.dropna(subset=[TARGET_COL])

############################
# 1) TYPE INFERENCE
############################
# Infer categorical vs continuous if not explicitly provided
user_cats = set[str](CATEGORICAL_COLS)

inferred_cats = set([
    c for c in PREDICTOR_COLS
    if (df[c].dtype == 'O') or (df[c].nunique() <= 10)
])
CATS = list(user_cats.union(inferred_cats))
CONT = [c for c in PREDICTOR_COLS if c not in CATS]

############################
# 2) UNIVARIATE FILTERING (p < 0.01)
############################
keep_cats = []
for c in CATS:
    # Build contingency table with target
    tbl = pd.crosstab(df[c], df[TARGET_COL])
    # If any category has zero counts, add a tiny value to avoid issues
    chi2, p, _, _ = stats.chi2_contingency(tbl + 1e-9)
    if p < 0.01:
        keep_cats.append(c)

keep_cont = []
# Mann-Whitney U on continuous vs target (binary)
for c in CONT:
    x1 = df.loc[df[TARGET_COL] == 1, c].dropna()
    x0 = df.loc[df[TARGET_COL] == 0, c].dropna()
    if len(x1) > 0 and len(x0) > 0:
        try:
            u, p = stats.mannwhitneyu(x1, x0, alternative='two-sided')
            if p < 0.01:
                keep_cont.append(c)
        except Exception:
            pass

selected_vars = keep_cats + keep_cont
if len(selected_vars) == 0:
    raise RuntimeError("No variables passed the p<0.01 filter. Loosen threshold or check data.")

############################
# 3) REDUNDANCY PRUNING
############################
# 3a) Continuous: Spearman |rho| <= 0.85
cont_sel = [c for c in keep_cont]
if len(cont_sel) > 1:
    corr = df[cont_sel].corr(method='spearman').abs()
    # Greedy prune: keep column with smallest mean corr
    to_keep = []
    dropped = set()
    cols = list(corr.columns)
    means = corr.mean().sort_values()
    for col in means.index:
        if col in dropped:
            continue
        to_keep.append(col)
        # Drop any columns highly correlated with this one
        high = corr[col][corr[col] > 0.85].index.tolist()
        for h in high:
            if h != col:
                dropped.add(h)
    cont_sel = [c for c in to_keep if c not in dropped]

# 3b) Categoricals: drop highly overlapping one-hot columns (>90% identical)
# Strategy: one-hot encode, then drop columns with Jaccard similarity > 0.90
cat_sel = []
if keep_cats:
    dummies = pd.get_dummies(df[keep_cats].astype('category'), dummy_na=False, drop_first=False)
    cols = list(dummies.columns)
    keep = []
    dropped = set()
    for i, c in enumerate(cols):
        if c in dropped:
            continue
        keep.append(c)
        v = dummies[c].values
        for j in range(i+1, len(cols)):
            c2 = cols[j]
            if c2 in dropped:
                continue
            v2 = dummies[c2].values
            inter = np.logical_and(v==1, v2==1).sum()
            union = np.logical_or(v==1, v2==1).sum()
            jacc = inter / union if union > 0 else 0.0
            if jacc > 0.90:
                dropped.add(c2)
    cat_dummy_cols = keep
else:
    dummies = pd.DataFrame(index=df.index)
    cat_dummy_cols = []

# Build final design matrix
X_cont = df[cont_sel].copy() if cont_sel else pd.DataFrame(index=df.index)
X_cat = dummies[cat_dummy_cols].copy() if len(cat_dummy_cols) else pd.DataFrame(index=df.index)
X = pd.concat([X_cont, X_cat], axis=1)
y = df[TARGET_COL].astype(int)

############################
# 4) TRAIN/VALIDATION SPLIT (75/25 stratified)
############################
X_train, X_val, y_train, y_val = train_test_split(
    X, y, test_size=0.25, stratify=y, random_state=RNG
)

############################
# 5) FIT CHAID (preferred) OR SKLEARN TREE (fallback)
############################
# CHAID expects categorical predictors.
# We'll bin continuous features to categorical bins, then combine with the dummy categoricals.

def make_categorical_frame(X_df, cont_cols, n_bins=5):
    X_cat_all = pd.DataFrame(index=X_df.index)
    # bin continuous
    for c in cont_cols:
        # quantile binning; duplicates='drop' to avoid errors when few uniques
        try:
            X_cat_all[c] = pd.qcut(X_df[c], q=n_bins, duplicates='drop')
        except Exception:
            # fallback to uniform bins
            X_cat_all[c] = pd.cut(X_df[c], bins=n_bins, include_lowest=True)
    # original cat dummies were already one-hot; convert back to labels
    # We can re-group dummies back to a single categorical per original variable if needed.
    # For simplicity, keep each dummy as its own binary categorical.
    for c in X_df.columns:
        if c not in cont_cols:
            X_cat_all[c] = X_df[c].astype(int).astype('category')
    return X_cat_all

if CHAID_AVAILABLE:
    # Build CHAID tree with 10-fold CV-like robustness by tuning alpha_split via CV grid
    X_train_cat = make_categorical_frame(X_train, cont_sel, n_bins=N_BINS)

    # Prepare data for CHAID: single pandas DataFrame with target + predictors
    train_df = X_train_cat.copy()
    train_df[TARGET_COL] = y_train.values

    # Simple CHAID fit (you can tune min_parent_node_size, max_depth, alpha_split)
    chaid_tree = CHAIDTree.from_pandas_df(
        train_df,
        dict([(c, "nominal") for c in X_train_cat.columns]),
        TARGET_COL,
        max_depth=5,
        min_parent_node_size=50,
        min_child_node_size=25,
        alpha_merge=0.05,
        alpha_split=0.01,
    )
    model = ("CHAID", chaid_tree)
else:
    # Fallback: entropy tree
    clf = DecisionTreeClassifier(
        criterion='entropy',
        max_depth=5,
        min_samples_leaf=25,
        random_state=RNG
    )
    clf.fit(X_train, y_train)
    model = ("DT", clf)

############################
# 6) 10-fold CROSS-VALIDATION (reporting)
############################
cv = StratifiedKFold(n_splits=10, shuffle=True, random_state=RNG)
cv_sens = []
cv_spec = []
cv_prec = []
cv_f1 = []

for tr_idx, te_idx in cv.split(X_train, y_train):
    X_tr, X_te = X_train.iloc[tr_idx], X_train.iloc[te_idx]
    y_tr, y_te = y_train.iloc[tr_idx], y_train.iloc[te_idx]

    if model[0] == "CHAID":
        X_tr_cat = make_categorical_frame(X_tr, cont_sel, n_bins=N_BINS)
        tmp_df = X_tr_cat.copy(); tmp_df[TARGET_COL] = y_tr.values
        m = CHAIDTree.from_pandas_df(
            tmp_df,
            dict([(c, "nominal") for c in X_tr_cat.columns]),
            TARGET_COL,
            max_depth=5,
            min_parent_node_size=50,
            min_child_node_size=25,
            alpha_merge=0.05,
            alpha_split=0.01,
        )
        # Predict by traversing leaves and assigning majority class
        X_te_cat = make_categorical_frame(X_te, cont_sel, n_bins=N_BINS)
        # Simple prediction: for each row, find leaf majority
        def predict_chaid(m, Xc):
            preds = []
            for _, row in Xc.iterrows():
                node = m.root
                while not node.is_leaf:
                    # Find matching child by node.split
                    split = node.split
                    attr = split.column
                    val = row.get(attr)
                    child = None
                    for ch in node.children:
                        if val in ch.rule:
                            child = ch; break
                    node = child if child is not None else node  # fallback
                    if child is None:
                        break
                # majority class at leaf
                majority = int(node.class_counts().idxmax())
                preds.append(majority)
            return np.array(preds)
        y_hat = predict_chaid(m, X_te_cat)
    else:
        m = DecisionTreeClassifier(
            criterion='entropy', max_depth=5, min_samples_leaf=25, random_state=RNG
        ).fit(X_tr, y_tr)
        y_hat = m.predict(X_te)

    tn, fp, fn, tp = confusion_matrix(y_te, y_hat, labels=[0,1]).ravel()
    sens = tp / (tp + fn) if (tp + fn) else np.nan
    spec = tn / (tn + fp) if (tn + fp) else np.nan
    prec = tp / (tp + fp) if (tp + fp) else np.nan
    f1 = 2 * (prec * sens) / (prec + sens) if (prec + sens) else np.nan
    cv_sens.append(sens)
    cv_spec.append(spec)
    cv_prec.append(prec)
    cv_f1.append(f1)

print("CV mean sensitivity:", np.nanmean(cv_sens))
print("CV mean specificity:", np.nanmean(cv_spec))
print("CV mean precision:", np.nanmean(cv_prec))
print("CV mean F1-Score:", np.nanmean(cv_f1))

############################
# 7) VALIDATION METRICS
############################
if model[0] == "CHAID":
    X_val_cat = make_categorical_frame(X_val, cont_sel, n_bins=N_BINS)
    def predict_chaid_final(m, Xc):
        preds = []
        for _, row in Xc.iterrows():
            node = m.root
            while not node.is_leaf:
                split = node.split
                attr = split.column
                val = row.get(attr)
                child = None
                for ch in node.children:
                    if val in ch.rule:
                        child = ch; break
                node = child if child is not None else node
                if child is None:
                    break
            majority = int(node.class_counts().idxmax())
            preds.append(majority)
        return np.array(preds)
    y_pred = predict_chaid_final(model[1], X_val_cat)
else:
    y_pred = model[1].predict(X_val)

# Confusion matrix & metrics
TN, FP, FN, TP = confusion_matrix(y_val, y_pred, labels=[0,1]).ravel()
sensitivity = TP / (TP + FN) if (TP + FN) else np.nan
specificity = TN / (TN + FP) if (TN + FP) else np.nan
precision = TP / (TP + FP) if (TP + FP) else np.nan
f1_score = 2 * (precision * sensitivity) / (precision + sensitivity) if (precision + sensitivity) else np.nan

print("Validation sensitivity:", sensitivity)
print("Validation specificity:", specificity)
print("Validation precision:", precision)
print("Validation F1-Score:", f1_score)

# PPV at 5% prevalence (as in paper)
prev = 0.05
ppv = (sensitivity * prev) / (sensitivity * prev + (1 - specificity) * (1 - prev))
print(f"Estimated PPV at {prev:.6%} prevalence:", ppv)

############################
# 8) EXTRACT HIGH-RISK GROUP RULES (>=90% RG in leaf)
############################
# Identify leaves with >= 0.90 target prevalence and print their rule paths

def describe_high_risk_leaves(model_name, model_obj, X_ref, y_ref):
    if model_name == "CHAID":
        # Traverse leaves
        leaves = []
        def dfs(node, path):
            if node.is_leaf:
                counts = node.class_counts()
                pos = counts.get(1, 0)
                tot = counts.sum()
                prop = pos / tot if tot else 0
                leaves.append((path, prop, tot))
            else:
                for ch in node.children:
                    cond = f"{node.split.column} in {list(ch.rule)}"
                    dfs(ch, path + [cond])
        dfs(model_obj.root, [])
        print("\nHigh-risk leaves (>=90% RG):")
        for path, prop, tot in leaves:
            if prop >= 0.90 and tot >= 30:  # require minimal support
                print(f" - Rule: {' AND '.join(path)} | RG%={prop:.2%}, n={tot}")
    else:
        # For sklearn tree, approximate purity in leaves
        from sklearn import tree
        leaf_ids = model_obj.apply(X_ref)
        groups = {}
        for lid, yi in zip(leaf_ids, y_ref):
            groups.setdefault(lid, []).append(int(yi))
        print("\nHigh-risk leaves (>=90% RG):")
        for lid, arr in groups.items():
            arr = np.array(arr)
            prop = arr.mean()
            n = len(arr)
            if prop >= 0.90 and n >= 30:
                print(f" - Leaf {lid} | RG%={prop:.2%}, n={n}")

# Use training data to describe leaves' purity (like the paper) and check on validation later
if model[0] == "CHAID":
    describe_high_risk_leaves("CHAID", model[1], make_categorical_frame(X_train, cont_sel, N_BINS), y_train)
else:
    describe_high_risk_leaves("DT", model[1], X_train, y_train)

############################
# 9) APPLY IDENTIFIED RULES TO VALIDATION (OPTIONAL)
############################
# If CHAID, the predict() already follows the rules. To mimic the paper's step
# (flagging members of the high-risk leaves), we can compute the share of
# validation samples falling into any high-risk leaf and their metrics. This is
# effectively captured by the confusion metrics computed above.

def regras_da_folha(clf, feature_names, leaf_id):
    """
    Retorna uma lista de condições (strings) que definem a regra da folha leaf_id.
    Obs: leaf_id é o id retornado por clf.apply(X).
    """
    tree = clf.tree_
    # mapa: nó -> (pai, is_left_child)
    parent = {0: (-1, None)}
    stack = [0]
    while stack:
        node = stack.pop()
        for child, is_left in ((tree.children_left[node], True),
                               (tree.children_right[node], False)):
            if child != _tree.TREE_LEAF:
                parent[child] = (node, is_left)
                stack.append(child)

    # subir do leaf_id até a raiz, coletando condições
    conds = []
    node = leaf_id
    while parent[node][0] != -1:
        p, is_left = parent[node]
        feat = feature_names[tree.feature[p]]
        thr = tree.threshold[p]
        if is_left:
            conds.append(f"{feat} <= {thr:.6g}")
        else:
            conds.append(f"{feat} > {thr:.6g}")
        node = p
    conds.reverse()
    return conds

def imprimir_regras_das_folhas(clf, X_ref, y_ref, folhas):
    # verificação: ids existentes na árvore
    existentes = set(np.where(clf.tree_.feature >= -2)[0])  # todos os nós
    for leaf in folhas:
        if leaf not in existentes:
            print(f"[AVISO] Folha {leaf} não existe nesta árvore.")
            continue
        # checar se é folha
        if not (clf.tree_.children_left[leaf] == _tree.TREE_LEAF and
                clf.tree_.children_right[leaf] == _tree.TREE_LEAF):
            print(f"[AVISO] Nó {leaf} não é folha.")
            continue
        regras = regras_da_folha(clf, X_ref.columns, leaf)
        # calcular n e %RG na folha (usando apply)
        ids = (clf.apply(X_ref.values) == leaf)
        n = ids.sum()
        rg_pct = y_ref[ids].mean() if n else 0.0
        print(f"\nFolha {leaf} | RG%={rg_pct*100:.2f}%, n={n}")
        for r in regras:
            print(" -", r)

# --- use assim (somente quando modelo for DT) ---
if model[0] == "DT":
    imprimir_regras_das_folhas(model[1], X_train, y_train, folhas=[33, 21, 38])

# --- EXTRA: imprimir árvore completa de decisão (formato legível) ---
from sklearn.tree import export_text

if model[0] == "DT":
    print("\n=== Árvore de Decisão Completa ===")
    tree_rules = export_text(
        model[1],
        feature_names=list(X_train.columns),
        show_weights=True
    )
    print(tree_rules)



from sklearn.tree import export_graphviz
import graphviz

if model[0] == "DT":
    dot_data = export_graphviz(
        model[1],
        out_file=None,
        feature_names=X_train.columns,
        class_names=["No-RG", "RG"],
        filled=True, rounded=True,
        special_characters=True,
        max_depth=5  # ajuste se quiser ver mais/menos níveis
    )
    graph = graphviz.Source(dot_data)
    graph.render("decision_tree", format="pdf", cleanup=True)
    print("Árvore salva em 'decision_tree.pdf'")



print("\nDone.")


