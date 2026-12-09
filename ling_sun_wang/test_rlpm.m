function test_rlpm
% Run in MATLAB with CVX configured: test_rlpm
rng(42);
n=2; T=3;
model=struct('mu',repmat([1.08;1.00],1,T),'A',zeros(n,n,T),'R1',ones(n,1),'R0',ones(T+1,1),'p',ones(n,T),'q',ones(n,T),'l',10*ones(n,T),'u',10*ones(n,T));
cfg=struct('lambda',1.75,'a',1.5,'theta',0.002,'epsilon',0.05,'objective','printed');
for mode={'printed','algebraic'}
    cfg.objective=mode{1};
    o=rlpm_solve(model,cfg);
    assert(o.maxViolation<1e-6);
    assert(abs(o.Omega-sqrt(-2*log(.05/2)))<1e-12);
    assert(abs(sum(o.initialDollarWeights)-1)<1e-6);
    assert(o.h0>=1.08-1e-5);
    assert(abs(o.tau-max(o.h0-cfg.a,0))<1e-5);
end
Y=.005+randn(200,n)*.02;
cfg.T=3;cfg.K=252;cfg.J=4;cfg.delta=.7;cfg.seed=42;cfg.support=10;cfg.shockMode='unitVariance';cfg.pqSource='historical';cfg.piGrid=logspace(-3,2,2000);
[m,d]=rlpm_estimate(Y,0,repmat(.001,T,1),cfg);
assert(max(abs(d.stateVariance-1))<1e-12);
assert(max(abs(d.stateMean))<1e-12);
assert(all(m.p(:)>=1-1e-10)&&all(m.q(:)>=1-1e-10));
assert(norm(m.A(:,:,2)*m.A(:,:,2)'-2*d.SigmaNew,'fro')<1e-10);
o=rlpm_solve(m,cfg);
assert(o.maxViolation<1e-6);
r=rlpm_realize(o,m,zeros(T,n),repmat(.001,T,1),cfg.theta);
assert(strcmp(r.status,'complete') || strcmp(r.status,'infeasible_realized_trade'));
disp('RLPM smoke checks passed.');
end
