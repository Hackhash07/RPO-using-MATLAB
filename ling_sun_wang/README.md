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
- The core functions above are one-stage functions. The confirmed Indian experiment below supplies the weekly data and rolling-stage orchestration. Original comparison-model replication and automatic data download remain out of scope.
- MATLAB/CVX runtime was unavailable when this branch was created. The smoke tests are supplied but not executed. An independent Python/SciPy check of the bounded robust-support primal and dual on ten seeded cases found max difference about 8e-8. The four-state variance calculation was independently checked. This does not certify the whole solver or paper's empirical findings.

## Source data for replication
https://mba.tuck.dartmouth.edu/pages/faculty/ken.french/data_library.html
The paper uses five industry portfolios, 1946–1986 training and 1987–2016 test. Original data vintage and precise estimation/adjustment choices must be established before claiming matching published tables.

## Confirmed Indian experiment (9 Dec 2026)

From repository root in MATLAB:
```matlab
addpath('ling_sun_wang')
test_rlpm
test_india_weekly
out=run_india_weekly('/path/to/data','/path/to/India_3M_Treasury.csv');
```

Inputs: apsez3yr.csv, nfil3yr.csv, HC3yr.csv, eternal3yr.csv and Indian 3-month annual Treasury yield in percent. Nifty is not invested in or used in the paper's VAR. CSV price columns prefer adjusted close, otherwise Price/Close; unadjusted input must be checked for corporate actions. No market data are bundled or substituted. Weekly close is last common trading date in Monday-Sunday calendar week; final potentially incomplete week is omitted. Treasury yield must precede each weekly endpoint, with at most 14 calendar days of staleness. Risk-free weekly proxy is prior yield times actual calendar days/365; forecast holds the current observed yield fixed for future seven-day periods. This is a cash carry proxy, not the realized market return of a traded T-bill.

Configuration: 80% training, 20% testing (split after weekly aggregation); T=10 weeks, lambda=1.75, a=1.20, theta=0.002, epsilon=0.05, cash allowed, both objectives. Omega=3.222718371465372, gamma=0.05/9. K=5 simulations per period (paper's K=trading days convention), J=4, delta=0.7, support +/-10, seed 42 plus stage index. Unit-variance GSP states and historical residual p/q selected explicitly. Each new stage uses only history through its origin (expanding window), and both variants use identical simulation draws. Last incomplete test stage executes a prefix of a full ten-week plan. Within each stage, trades are specified in scaled units as in the paper. Actual transaction costs are charged on buys and sells; across stages exact self-financing target allocation is solved by bisection, with no initial cost as in the paper. Negative realized holdings beyond tolerance stop execution; no invisible borrowing or trade repair. Metrics compare only the common completed prefix, and failed dates are saved in stages. Equal-weight buy-and-hold is included as a simple benchmark, not a replication of every comparison model in the paper. Turnover is gross traded risky notional divided by pre-trade wealth; annual mean and volatility use 52 weeks. Total fees are in units of initial wealth.

The algebraic objective variant replaces gamma+1 with lambda+1 while retaining the paper's SOCP terms. It is not an author-approved erratum or a verified global upper bound: the positive-part simplification in (4.12) also needs care when its argument is negative. The two modes should be interpreted as distinct research specifications. The target 1.20 is a penalty threshold, not a guarantee.

Outputs: summary.csv, weekly_wealth.csv, results.mat (including forecasts, p/q, every stage plan, data provenance and solver residuals), wealth.png, returns.png, weights_printed.png, weights_algebraic.png in rlpm_weekly_output.

Validation actually executed outside MATLAB: independent Python/SciPy root comparison for 1,000 randomized stage-boundary fee problems, maximum absolute root/residual discrepancy 2.84217e-14; four-asset raw shock variances [0.0615972222,0.05875,0.05375,0.0463888889], normalized variances one to floating precision. MATLAB integration tests are committed but not executed: MATLAB/CVX and original five CSVs were unavailable. No Indian market performance numbers are claimed.
