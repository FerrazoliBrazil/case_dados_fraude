/* =====================================================================
Processo inicial de EDA - Analise exploratória de dados
Construção de uma ABT( Tabela Base Analítica)  - Fonte dos dados:
6 Datasets e 1 objetivo: relacionar os dados, juntá-los em uma
unica tabela e avaliar o modelo de 
fraude atual e gerar recomendações para a área de negócios
 ===================================================================== */

/* =====================================================================
Conhecendo o terreno: Usando o BigQuery - após a configuração inicial do projeto 
e a organização das tabelas, iniciei avaliando a estrutura( INFORMATION_SCHEMA ) de cada tabela,
seus dados e seus tipos através da interface de Preview do BigQuery, 
evitando assim processamentos que gerem custos desnecessários no início.
===================================================================== */


/* =====================================================================
Próximo passo: avaliação de redundância de registros, dados nulos e 
granularidade de cada tabela
===================================================================== */


SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  id_categoria)          AS chaves_distintas,
    COUNTIF(id_categoria IS NULL)           AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT id_categoria) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.dim_categorias`;

Linha	 total_registros	  chaves_distintas	  chaves_nulas	  diferenca_duplicatas
1	     8374	              8374	              0	             0	
------------------------------------------------------------------------
SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  sigla_pais)          AS chaves_distintas,
    COUNTIF(sigla_pais IS NULL)           AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT sigla_pais) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.dim_paises`;

Linha	  total_registros	  chaves_distintas	   chaves_nulas	  diferenca_duplicatas
1	       57	               57	                0	              0	
---------------------------------------------------------------------
SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  id_transacao)          AS chaves_distintas,
    COUNTIF(id_transacao IS NULL)           AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT id_transacao) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.score_modelo`;

Linha	total_registros	  chaves_distintas	  chaves_nulas	  diferenca_duplicatas
1	     150200	             150200	              0	          0	

--------------------------------------------------------------------------
SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  id_transacao)          AS chaves_distintas,
    COUNTIF(id_transacao IS NULL)           AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT id_transacao) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.scores_comportamentais`;

Linha	total_registros	  chaves_distintas	      chaves_nulas	   diferenca_duplicatas
1	     150200	          150200	                0	               0 	
----------------------------------------------------------------------------------
SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  id_transacao)          AS chaves_distintas,
    COUNTIF(id_transacao IS NULL)           AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT id_transacao) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.scores_financeiros`;

Linha	  total_registros	  chaves_distintas	       chaves_nulas	  diferenca_duplicatas
1	       150200	           150200	                0	               0	
--------------------------------------------------------------------------------------
SELECT 
    COUNT(*) AS total_registros,
    COUNT (DISTINCT  id_transacao) AS chaves_distintas,
    COUNTIF(id_transacao IS NULL) AS chaves_nulas,
    COUNT(*) - COUNT(DISTINCT id_transacao) AS diferenca_duplicatas
FROM `capstone_fraude_SQL.transacoes`;

Linha	total_registros	   chaves_distintas	      chaves_nulas	   diferenca_duplicatas
1	     150200	            150200	                0	              0

/*====================================================================
Resultado da analise acima: tudo certo, granularidade de 1 confirmada em todas nossas 
tabelas ligadas as transações.
=======================================================================*/

/*====================================================================
Próximo passo: criar o esquema de relacionamentos entre os datasets.
Durante a exploração do "terreno", tentei encontrar possíveis relacionamentos entre as tabelas. 
Constatei que scores de classificação estavam espalhados em três tabelas diferentes( score_modelo, scores_comportamentais, scores_financeiros),
e todos vinculados ao id_transacao, não fazia sentido deixa-los separados.(Necessidade clara de Joins)
Durante a mesma análise de reconhecimento, encontrada uma coluna chamada "is_teste", localizada na tabela transacoes, o que indicava possíveis registros a serem desconsiderados em nossa criação da tabela ABT(Tabela Base Analítica). Ao executar a seguinte query encontramos 200 registros que deveriam ser retiradod da ABT:
========================================================================*/

 SELECT 
  COUNT(*) AS total_registros,
  (
    SELECT 
      COUNT(*) 
    FROM `capstone_fraude_SQL.transacoes` 
    WHERE is_teste=1
  ) AS total_testes,
FROM `capstone_fraude_SQL.transacoes`; 

Linha	  total_registros	    total_testes
1	       150200	            200	


/* ========================================================================
Apenas para facilitara visualização dos datasets criei um fluxo visual de todas as tabelas usando o Gemini, 
importando os arquivos CSV, executei a seguinte Prompt:
Use a primeira e segunda linhas de cada csv e tente relacionar estas tabelas e criar visualmente um fluxo de cardinalidade e relacionamento entre elas.
(O Resultado pode ser visto em assets> Diagrama-entidades.png )

==========================================================================*/

/* =====================================================================
   ANÁLISE DE FRAUDE EM TRANSAÇÕES — construção da tabela de modelagem
   Base: abt_fraude (150.000 linhas × 20 colunas), grão = 1 transação
   Dialeto: BigQuery (GoogleSQL / Standard SQL)
   ===================================================================== */

-- Ajuste o projeto e o dataset conforme o seu ambiente do BigQuery.
-- Todas as tabelas fonte (transacoes, scores_*, dim_*) devem estar no
-- mesmo dataset que a abt_fraude criada abaixo.

/* ---------------------------------------------------------------------
   0) CONSTRUÇÃO DA TABELA DE MODELAGEM (abt_fraude)
   Une as 4 tabelas no grão de transação e remove registros de teste.
   As dimensões (dim_paises, dim_categorias) não entram aqui — são usadas
   apenas para enriquecer a análise.
   --------------------------------------------------------------------- */

/*--- POR EXCESSO DE ZELO, preferi usar o LEFT JOIN para avaliar se algum campo poderia estar vindo com dados nulos, 
não avaliados anteriormente---------------------------------------------------*/

CREATE OR REPLACE TABLE `unipdsaula-512923.capstone_fraude_SQL.abt_fraude_versao_inicial` AS
SELECT
    t.id_transacao,
    t.produto,
    dc.departamento AS categoria_produto,
    t.valor_compra,
    dp.nome_pais AS pais,
    dp.regiao AS regiao,	
    dp.moeda_local,
    sf.moeda_calculo,
    sf.recalculado,
    t.canal_venda,
    t.entrega_doc_1,
    dc.requer_doc_adicional,
    t.entrega_doc_2,
    t.entrega_doc_3,
    sc.score_1 AS score_comportamental_1,
    sc.score_2 AS score_comportamental_2,
    sc.score_4 AS score_comportamental_3,
    sc.score_5 AS score_comportamental_4,
    sc.score_7 AS score_comportamental_5,
    sf.score_3 AS score_financeiro_1,
    sf.score_6 AS score_financeiro_2,
    sf.score_9 AS score_financeiro_3,
    sf.score_10 AS score_financeiro_4,
    sm.score_8 AS score_modelo_1,
    dc.nivel_risco_categoria,
    sm.score_fraude_modelo,
    sm.fraude AS fraude_status,
    t.data_compra,
    sc.dt_calculo_score,
    sm.threshold_decisao

FROM `capstone_fraude_SQL.transacoes`  As t
LEFT JOIN `capstone_fraude_SQL.scores_comportamentais` AS sc
ON t.id_transacao = sc.id_transacao
LEFT JOIN `capstone_fraude_SQL.scores_financeiros` AS sf
ON t.id_transacao = sf.id_transacao
LEFT JOIN `capstone_fraude_SQL.score_modelo` AS sm
ON t.id_transacao = sm. id_transacao
LEFT JOIN `capstone_fraude_SQL.dim_paises` AS dp
ON t.pais = dp.sigla_pais
LEFT JOIN `capstone_fraude_SQL.dim_categorias` AS dc
ON t.categoria_produto = dc.id_categoria
WHERE t.is_teste=0;

/*===================Registros incompletos========================*/

/*===================================================================================
Após a criação da tabela base com a Query acima encontrei alguns registros com informações incompletas, ou inconsistentes. 
1)Colunas com dados não preenchidos(informação incompletas): pais/ região / moeda local com valores NULL. 
(Possibilitaria avaliar com erro a taxa de fraude pelo segmento de regiões se a quantidade de registros com a informação nula for muito alta)
================================================================================*/

---Contando registros com NUll nas colunas: pais, regiao, moeda_local

SELECT 
  COUNT(*)
 FROM `unipdsaula-512923.capstone_fraude_SQL.abt_fraude_versao_inicial` 
WHERE pais IS NULL OR regiao IS NULL OR moeda_local IS NULL;  

--RESULTADO: 194 REGISTROS – poderiam ser excluídos, representam 0,13% do total de registros.

/*===================Registros incosistentes========================*/

/*===================================================================================
2)Informações inconsistentes. 
2.1 Diferença entre campos de data.
Alguns registros de data do cálculo do score eram inferiores a data da transação( não seria possível calcular um score antes da transação ser realizada).
2.2 Incompatibilidade de categorias e seus respectivos produtos: Os produtos e suas categorias quase que na totalidade não se compatibilizam( Exemplo: Cortina Blackout vinculada a categoria de Brinquedos ou Bomba de óleo na categoria Alimentos)- Desconsiderar usar o descritivo da categoria para uma analise por categoria
================================================================================*/

---Contando incompatibilidade de datas

SELECT
    *
FROM `unipdsaula-512923.capstone_fraude_SQL.abt_fraude_versao_inicial` 
WHERE date(data_compra)>date(dt_calculo_score);

--RESULTADO: 111.511 REGISTROS – representam mais de 74% de registros com INCOMPATIBILIDADE DE DATAS.

/*============================================================================
Como o foco do case é apresentar a construção dda ABT, e oferecer informações para tomada de decisão sobre fraudes, 
irei continuar com o uso do dataset sem a limpeza, portanto, não considerando estes 111.511 registros como inválidos. 

Próximo passo: Refazendo tabela ABT enxugando algumas variáveis, reconhecendo o perfil das fraudes e construindo indicadores(features).
========================================================================================*/




/*===========CRIANDO VERSÃO ENXUTA E FINAL PARA INICIO DO ESTUDO SOBRE AS FRAUDES============*/

CREATE OR REPLACE TABLE `unipdsaula-512923.capstone_fraude_SQL.abt_fraude_versao_final` AS (
    SELECT
        cb.score_1,
        cb.score_2,
        fi.score_3,
        cb.score_4,
        cb.score_5,
        fi.score_6,
        t.pais,
        cb.score_7,
        t.produto,
        t.categoria_produto,
        mo.score_8,
        fi.score_9,
        fi.score_10,
        t.entrega_doc_1,
        t.entrega_doc_2,
        t.entrega_doc_3,
        t.data_compra,
        t.valor_compra,
        mo.score_fraude_modelo,
        mo.fraude
    FROM `capstone_fraude_SQL.transacoes` t
    JOIN `capstone_fraude_SQL.scores_comportamentais` cb ON cb.id_transacao = t.id_transacao
    JOIN `capstone_fraude_SQL.scores_financeiros`     fi ON fi.id_transacao = t.id_transacao
    JOIN `capstone_fraude_SQL.score_modelo`          mo ON mo.id_transacao = t.id_transacao
    WHERE t.is_teste = 0      -- remove 200 transações de teste (150.200 -> 150.000)
);



