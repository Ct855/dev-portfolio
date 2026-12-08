using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class Enemy_Skeleton : Enemy
{
    [Header("移动信息")]
    [SerializeField] private float MoveSpeed;
    [SerializeField] private bool isWalking;
    [Header("玩家检测")]
    [SerializeField] private float PlayerCheckDistance;
    [SerializeField] private LayerMask whatIsPlayer;
    [SerializeField] private Transform Sight;
    private RaycastHit2D isPlayerDetected;
    private bool isAttacking;
    private bool CatchPlayer;
    [Header("受击僵直")]
    protected bool CanbeStunned;
    [SerializeField] protected bool isStunned;
    [SerializeField] private  float StunnedDuration;
    [SerializeField] private Vector2 StunnedDir;
    [SerializeField] protected GameObject counterImage;
    protected override void Start()
    {
        base.Start();
    }

    // Update is called once per frame
    protected override void Update()
    {
        base.Update();
        if (isKnocked)
        {
            isWalking = false;
            isAttacking = false;
            CatchPlayer = false;
            AnimatorController();
            return;
        }
        if (isAttacking)
        {
            // 攻击动画播完前保持锁定：原地不动，isAttacking 只由 AttackStateBehaviour.OnStateExit -> AttackOver() 复位
            RB.velocity = new Vector2(0, RB.velocity.y);
            isWalking = false;
            CatchPlayer = false;
        }
        else if (isPlayerDetected) {
            if (isPlayerDetected.distance > 0.5)
            {
                RB.velocity = new Vector2(MoveSpeed * facingdir * 2, RB.velocity.y);
                CatchPlayer = true;
                isWalking = false;
            }
            else
            {
                RB.velocity = new Vector2(0, RB.velocity.y);
                isAttacking = true;
                isWalking = false;
                CatchPlayer = false;
            }
        }
        else
        {
            CatchPlayer = false;
            Movement();
        }
        if (!isGrounded || isWall)
        {
            Flip();
        }
        AnimatorController();
    }
    
    private void Movement()
    {
        if (!isAttacking)
        {
            RB.velocity = new Vector2(MoveSpeed * facingdir, RB.velocity.y);
            isWalking = true;
            CatchPlayer = false;
        }
        else
        {
            RB.velocity = new Vector2(0, RB.velocity.y); // 攻击时强制停止水平移动
            isWalking = false;
        }

    }
    protected override void CollisionChecks()
    {
        base.CollisionChecks();
        isPlayerDetected = Physics2D.Raycast(transform.position, Vector2.right, PlayerCheckDistance * facingdir, whatIsPlayer);
    }
     protected override void OnDrawGizmos()
    {
        base.OnDrawGizmos();
        Gizmos.color = Color.red;
        Gizmos.DrawLine(Sight.position, new Vector3(Sight.position.x + PlayerCheckDistance * facingdir, Sight.position.y));   
    }
    protected void AnimatorController()
    {
        anima.SetBool("isWalking", isWalking);
        anima.SetBool("isAttacking",isAttacking);
        anima.SetBool("CatchPlayer", CatchPlayer);
        anima.SetBool("Stun", isStunned);
    }
    public void AttackTrigger()
    {
        CheckAttackTargets();
    }
    protected override void OnAttackHit(Collider2D target)
    {
        if (target.TryGetComponent(out player p))
        {
            p.GetDamage(facingdir); // 传入朝向
        }
    }
    public override void AttackOver()
    {
        isAttacking = false;
    }
    public override void GetDamage(float attackerFacingDir) // 重新写
    {
        // 僵直时间变长后，受击中再次受击会叠加第二个协程、提前解锁僵直，先停掉上一轮

        if (isStunned)
        {
            isStunned = false;
        }
       else if (canbeStunned())
        {
            isStunned = true;
        }
        StopCoroutine("HitKnockBack"); //掐死HitKnockBack进程清除状态防止僵直叠加，这里只有0.07秒与攻击间隔相差很多所以有没有没有差异
        base.GetDamage(attackerFacingDir);
    }
    protected override IEnumerator HitKnockBack() // 重新写
    {
        isKnocked = true;
        if (isStunned)
        {
            RB.velocity = new Vector2(StunnedDir.x * attackerFacingDir, StunnedDir.y);// 击晕情况下推离
            yield return new WaitForSeconds(StunnedDuration);    // 然后挂起Stunned1Duration时间
        }
        else
        {
            RB.velocity = new Vector2(knockbackDir.x * attackerFacingDir, 0);// 普通情况下短促推离
            yield return new WaitForSeconds(KnockBackDuration);
        }
        isKnocked = false;
        isStunned = false;
    }
    public void OpenCounterAttackWindow()
    {
        CanbeStunned = true;
        counterImage.SetActive(true);
    }
    public void CloseCounterAttackWindow()
    {
        CanbeStunned = false;
        counterImage.SetActive(false);
    }
    public bool canbeStunned()
    {
        if (CanbeStunned)
        {
            CloseCounterAttackWindow();
            return true;
        }
        return false;
    }
    public override void GetStunned(float attackerFacingDir) // 添加可被击晕的方法，可以接入任何受攻击方法
    {
        isStunned = true;
        StopCoroutine("HitKnockBack");// 受击前先清除上一次受击的状态防止叠加起来一直处于晕眩状态，与受击同理
        base.GetDamage(attackerFacingDir);
    }
}
