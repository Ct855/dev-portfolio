using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class player : Entity
{
    public GameObject Sword;//{  get; private set; }
    public SkillManager skill { get; private set; }
    private bool catchSword;
    private bool aimSword;
    private float catchSwordTimer;                       
    private const float CATCH_SWORD_DURATION = .3f;

    [Header("移动信息 ")]
    [SerializeField] private float movespeed;
    [SerializeField] private float xInput;
    [SerializeField] private float jump;
    [SerializeField] private bool isMoving;

    [Header("冲刺信息")]
    [SerializeField] private float dashDuration;
    [SerializeField] private float dashTime;
    [SerializeField] private float dashSpeed;
    [SerializeField] private float dashCoolDown;
    [SerializeField] private float dashCoolDownTime;
    [SerializeField] private bool isDashing;
    [Header("攻击信息")]
    [SerializeField] private bool isAttacking;
    [SerializeField] private int comboCounter;
    [SerializeField] private float comboTime;
    [SerializeField] private float comboTimeCounter;
    [Header("招架信息")]
    [SerializeField] private bool isCounterAttacking;   // 处于招架判定窗口
    [SerializeField] private float counterAttackTimer;                    // 窗口倒计时
    private bool successfullyCounterAttacked;            // 招架成功，正在播反击
    [SerializeField] private float CounterAttackDuration = .2f;
    [SerializeField] private float CounterTime;
    [SerializeField] private float CounterAttackCooldowmTimer;
    protected override void Start()
    {
        base.Start();
        skill = SkillManager.instance;
    }
    // Update is called once per frame
    protected override void Update()
    {
        base.Update();
        checkstatues();
        CheckInput();
        Movement();

        dashCoolDownTime -= Time.deltaTime;
        dashTime -= Time.deltaTime;
        comboTimeCounter -= Time.deltaTime;
        counterAttackTimer -= Time.deltaTime;
        CounterAttackCooldowmTimer -= Time.deltaTime;
        if (catchSwordTimer > 0) // 在没有使用状态机的情况下使用计时器在动画完成一定时间后自动退出
        {
            catchSwordTimer -= Time.deltaTime;
            if (catchSwordTimer <= 0)
                catchSword = false;      // 计时结束才退出接剑状态
        }

        if (counterAttackTimer < 0)
        {
            isCounterAttacking = false;
        }
        FlipController();
        AnimatorController();
    }

    private void checkstatues()
    {
        if (dashCoolDownTime > 0)
        {
            isDashing = true;
        }
        else
        {
            isDashing = false;
        }
    }



    private void CheckInput()
    {
        xInput = Input.GetAxisRaw("Horizontal");
        if (Input.GetKeyDown(KeyCode.Mouse0))
        {
            StartAttackEvent();
        }
        if (Input.GetKeyDown(KeyCode.Mouse1))
        {
            StartCounterAttack();
        }
        if (Input.GetKeyDown(KeyCode.Space))
        {
            Jump();
        }
        if (Input.GetKeyDown(KeyCode.LeftShift))
        {
            DashAbility();

        }
        AimAbility();

    }
    private void AimAbility() { 
        if(!isGrounded || dashTime > 0 || isCounterAttacking || successfullyCounterAttacked) { return; }
    
            aimSword =( Input.GetKey(KeyCode.Q) && HasNoSword());

    }
    public void AssignNewSword(GameObject newsword)
    {
        Sword = newsword;
    }
    
       public void CatchSword()
    {
        catchSword = true;
        catchSwordTimer = CATCH_SWORD_DURATION;

        if (Sword)
        {
            // 剑从哪边飞回来就转向哪边，否则接剑动画镜像看着别扭
            if ((Sword.transform.position.x < transform.position.x && facingdir == 1) ||
                (Sword.transform.position.x > transform.position.x && facingdir == -1))
                Flip();

            Destroy(Sword);
            Sword = null;                 // 清引用，别留销毁对象
        }

        // 接剑优先级最高，清掉会跟它抢动画的状态
        isAttacking = false;
        isCounterAttacking = false;
        successfullyCounterAttacked = false;
        RB.velocity = new Vector2(0, RB.velocity.y);   // 只锁水平，落地时接剑不会僵在半空
    }

    public bool HasNoSword()
    {
        if (!Sword)
        {
            return true;
        }
        Sword.GetComponent<SwordSkillController>().ReturnSword();
        return false;
    }
    private void StartCounterAttack()
    {
        if (!isGrounded || dashTime > 0 || isAttacking || successfullyCounterAttacked ) return;
        if(CounterAttackCooldowmTimer > 0) { return; }
        isCounterAttacking = true;
        counterAttackTimer = CounterAttackDuration;
        CounterAttackCooldowmTimer = CounterTime;
    }
    private void StartAttackEvent()
    {
        if (!isGrounded || dashTime > 0 || isCounterAttacking || successfullyCounterAttacked) { return; }
        if (comboTimeCounter < 0)
        {
            comboCounter = 0;
        }
        isAttacking = true;
        comboTimeCounter = comboTime;
    }

    private void DashAbility()
    {
        if (dashCoolDownTime < 0)
        {
            dashTime = dashDuration;
            dashCoolDownTime = dashCoolDown;
            SkillManager.instance.clone.CreateClone(transform); //传入玩家位置信息，冲刺时复制克隆体
        }
    }

    private void Movement()
    {
        if (isAttacking || isCounterAttacking || successfullyCounterAttacked || catchSword || aimSword)
        {
            RB.velocity = new Vector2(0, 0);
        }
        else if (dashTime > 0)
        {
            RB.velocity = new Vector2( facingdir* dashSpeed, RB.velocity.y);
        }
        else
        {
            RB.velocity = new Vector2(movespeed * xInput, RB.velocity.y);
        }
    }

    public void Jump()
    {
        if(isGrounded)
            RB.velocity = new Vector2(RB.velocity.x, jump);

    }
    public void AnimatorController()
    {
        isMoving = RB.velocity.x != 0;
        anima.SetFloat("yVelocity", RB.velocity.y );
        anima.SetBool("isMoving", isMoving);
        anima.SetBool("isGrounded", isGrounded);
        anima.SetBool("isDashing", dashTime > 0);
        anima.SetBool("isAttacking", isAttacking);
        anima.SetInteger("comboCounter", comboCounter);
        anima.SetBool("SucceedCounterAttack", successfullyCounterAttacked);
        anima.SetBool("CounterAttack", isCounterAttacking);
        anima.SetBool("CatchSword", catchSword);
        anima.SetBool("AimSword", aimSword);
    }

    public void FlipController()
    {
        if(RB.velocity.x  >  0 && !facingRig)
        {
            Flip();
        }else if(RB.velocity.x < 0 && facingRig){
            Flip();
        }

    }
    protected override void OnDrawGizmos()
    {
        base.OnDrawGizmos();

    }
    public override void AttackOver()
    {
        isAttacking = false;
        comboCounter++;
        if (comboCounter > 2)
        {
            comboCounter = 0;
        }
    }
    protected override void OnAttackHit(Collider2D target)
    {
        if (target.TryGetComponent(out Entity entity))
        {
            if (successfullyCounterAttacked) // 格挡反击可以击晕敌人
            {
                entity.GetStunned(facingdir);
            }
            else
            {
                entity.GetDamage(facingdir);      // ← 改这里，facingdir = 玩家自己的朝向
            }
        }
    }
    public override void GetDamage(float attackerFacingDir)
    {
        if (isCounterAttacking)// 招架反击不受伤
        {
            successfullyCounterAttacked = true;
            isCounterAttacking = false;
            return;
        }
        base.GetDamage(attackerFacingDir);
    }
    public void AttackTrigger()
    {
        CheckAttackTargets();
    }
    public void CounterAttackOver()
    {
        successfullyCounterAttacked = false;
    }
}
