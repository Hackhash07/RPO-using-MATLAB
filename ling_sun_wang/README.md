# Ling–Sun–Wang multi-period RLPM
Source: Aifan Ling, Jie Sun and Meihua Wang, manuscript dated 3 Dec 2018, published EJOR 285(1), 81–95 (2020).
https://www.sciencedirect.com/science/article/pii/S0377221719300141

## Run
Requires MATLAB with CVX configured. From the repository root:
```matlab
addpath('ling_sun_wang')
test_rlpm
```
For real data, prepare Y as a chronological matrix of log returns, one row per rebalance interval, and riskyTest as chronological SIMPLE returns at the same interval. All decimal, not percent. Never fit on test observations. rfInitial is the last known period simple risk-free return; rfFuture is the ex-ante forecast vector of length T; rfTest is the realized vector. The market index is not automatically an investable asset.

```matlab
cfg = struct('T',10,'K',252,'J',4,'delta',0.7,'seed',42, ...
    'support',10,'shockMode','unitVariance','pqSource','historical', ...
    'piGrid',logspace(-3,2,2000),'lambda',1.75,'a',0.85, ...
    'theta',0.002,'epsilon',0.05,'objective','printed');
% Example ONLY: annual interval; use a period-consistent rate.
rfInitial=0.015; rfFuture=repmat(0.015,cfg.T,1);
[model,diagnostics]=rlpm_estimate(Y,rfInitial,rfFuture,cfg);
plan=rlpm_solve(model,cfg);
result=rlpm_realize(plan,model,riskyTest,rfTest,cfg.theta);
```

## Equation audit and limits
- Eq. (4.14): literal objective coefficient 1+gamma. Direct simplification of (4.12) gives 1+lambda instead; choose 'algebraic' to investigate that version. This is not claimed to be an author-approved erratum. All other terms are kept the same.
- Eq. (5.4): for even J, weighted mean is zero, but variance equals product(alpha)*sum(1./alpha), not generally one. 'literal' reproduces the states; 'unitVariance' divides by their standard deviation. Five assets, J=4: raw variances approximately [0.061877,0.059928,0.056532,0.051569,0.044918].
- Symmetric positive-definite covariance square root, MLE denominator, no hidden regularization. VAR fitted only to supplied history. Eq. (5.8) conditional simulated covariance estimated by averaging within-period scenario covariances. This is an explicit interpretation of the manuscript's ambiguous covariance update.
- Eq. (5.6) uses a first-order cumulative-log-to-gross approximation, not exact compounding or full VAR cumulative covariance. Exact compounding is used in realized execution.
- Deviation estimation uses a finite positive grid and the limiting standard deviation. These are empirical approximations, not certified population upper bounds. Independence of primitive factors, support validity and valid deviation bounds are needed for the probability guarantee (Chen, Sim and Sun, 2007). Whitening alone is not independence. Literal non-unit-variance states do not meet the manuscript's stated standardization.
- The terminal norm is the support of the asymmetric ellipsoid without the box. With finite support it can overestimate the support, so it is retained as an outer bound, not labeled an exact finite-support equality.
- Cash is nonnegative; the planned cash inequality may leave slack. Actual execution retains surplus and stops on infeasible trades, rather than borrowing or clipping allocations. No transaction costs at the initial allocation as in eq. (2.3).
- No automatic data download, choice of asset universe, period, train/test cutoff, stage-boundary execution policy or original comparison-model replication. These require experiment settings. The above is a one-stage implementation.
- MATLAB/CVX runtime was unavailable when this branch was created. The smoke tests are supplied but not executed. An independent Python/SciPy check of the bounded robust-support primal and dual on ten seeded cases found max difference about 8e-8. The four-state variance calculation was independently checked. This does not certify the whole solver or paper's empirical findings.

## Source data for replication
https://mba.tuck.dartmouth.edu/pages/faculty/ken.french/data_library.html
The paper uses five industry portfolios, 1946–1986 training and 1987–2016 test. Original data vintage and precise estimation/adjustment choices must be established before claiming matching published tables.
