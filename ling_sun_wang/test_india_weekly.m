function test_india_weekly
% MATLAB tests. Run test_rlpm first, then this function.
rng(42);
for i=1:100
    h=rand(5,1); h=h/sum(h)*(1+rand);
    w=rand(5,1); w=w/sum(w);
    [v,f,tr]=rlpm_boundary(h,w,.002);
    assert(abs(v+f-sum(h))<1e-10);
    assert(abs(f-.002*sum(abs(v*w(2:end)-h(2:end))))<1e-10);
    assert(abs(f-.002*tr*sum(h))<1e-10);
end
% Known 100% cash -> 100% stock and reverse (one risky asset).
[v,f]=rlpm_boundary([1;0],[0;1],.002);
assert(abs(v-1/1.002)<1e-12&&abs(f-(1-v))<1e-12);
[v,f]=rlpm_boundary([0;1],[1;0],.002);
assert(abs(v-.998)<1e-12&&abs(f-.002)<1e-12);
% CSV fixture exercises descending order, percentages, missing final week,
% adjusted price priority, as-of yield selection and calendar carry.
folder=tempname; mkdir(folder); cleanup=onCleanup(@()rmdir(folder,'s'));
d=datetime(2024,1,1)+caldays((0:139)');
d=d(weekday(d)>=2 & weekday(d)<=6);
p=100*(1.001).^(0:numel(d)-1)';
paths=cell(1,4);
for i=1:4
    paths{i}=fullfile(folder,sprintf('stock%d.csv',i));
    tbl=table(flipud(string(d,'yyyy-MM-dd')),flipud(p*i),flipud(p*i*2), ...
        'VariableNames',{'Date','Adj Close','Price'});
    writetable(tbl,paths{i});
end
yd=d; y=5+zeros(size(yd)); y(end)=99;
treasury=fullfile(folder,'treasury.csv');
writetable(table(string(yd,'yyyy-MM-dd'),y,'VariableNames',{'Date','Yield'}),treasury);
D=rlpm_weekly_data(paths,treasury);
assert(all(D.yieldDate<D.dates));
assert(all(abs(D.returns(:)-((1.001)^5-1))<1e-10));
assert(all(abs(D.rf-.05*7/365)<1e-12));
assert(numel(D.dates)==19&&abs(D.prices(1,1)-p(5))<1e-10);
% Synthetic end-to-end: 111 weekly returns, 88 train, 23 test, last
% partial stage. Cash carry dominates low-return assets but VAR full rank.
N=111; n=4; dates=datetime(2021,1,1)+caldays(7*(0:N)');
r=-.004+.0003*randn(N,n);
D=struct('dates',dates,'returns',r,'logReturns',log1p(r), ...
    'rf',repmat(.001,N,1),'yieldAsOf',repmat(.001*365/7,N+1,1));
cfg=struct('T',10,'K',5,'J',4,'delta',.7,'seed',42,'support',10, ...
    'shockMode','unitVariance','pqSource','historical','piGrid',logspace(-3,2,500), ...
    'lambda',1.75,'a',1.2,'theta',.002,'epsilon',.05,'trainFraction',.8);
o=rlpm_weekly_backtest(D,cfg,{'A','B','C','D'});
assert(o.trainingWeeks==88&&o.testingWeeks==23&&o.comparableWeeks==23);
for j=1:2
    assert(o.summary.Status(j)=="complete");
    assert(numel(o.stages{j})==3);
    assert(isequal([o.stages{j}.trainingRows],[88 98 108]));
    assert(isequal([o.stages{j}.weeksExecuted],[10 10 3]));
    assert(all(abs(sum(o.weights{j},2)-1)<1e-7));
    assert(all(arrayfun(@(x)x.plan.maxViolation<1e-6,o.stages{j})));
end
% Change only FUTURE test returns; first-stage plan must not change.
D.returns(89:end,:)=D.returns(89:end,:)*1.1;
D.logReturns=log1p(D.returns);
o2=rlpm_weekly_backtest(D,cfg,{'A','B','C','D'});
for j=1:2
    assert(norm(o.stages{j}(1).plan.initialDollarWeights-o2.stages{j}(1).plan.initialDollarWeights)<1e-7);
end
disp('Indian weekly integration tests passed.');
end
