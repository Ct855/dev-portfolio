using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class Entity : MonoBehaviour
{
    protected Rigidbody2D RB;
    protected Animator anima;
    protected EntityFx fx;
    public int facingdir = 1;
    protected bool facingRig = true;
    [Header("碰撞信息")]
    [SerializeField] protected Transform groundCheck;
    [SerializeField] protected float groundcheckDistancce;
    [SerializeField] protected LayerMask whereIsGround;
    [SerializeField] protected Transform WallCheck;
    [SerializeField] protected float WallCheckDistancee;
    protected bool isGrounded;
    protected bool isWall;
    [Header("攻击信息")]
    public Transform AttackCheck;
    public float AttackCheckRadius;
    [SerializeField] protected LayerMask attackTargetLayer;
    [Header("受击反馈")]
    [SerializeField] protected Vector2 knockbackDir;
    protected bool isKnocked;
    protected float attackerFacingDir;
    [SerializeField] protected float KnockBackDuration;
    [SerializeField] protected bool CanbeAttack;

    protected virtual void Start()
    {
        fx = GetComponentInChildren<EntityFx>();
        RB = GetComponent<Rigidbody2D>();
        anima = GetComponentInChildren<Animator>();
    }
    protected virtual void CollisionChecks()
    {
        isGrounded = Physics2D.Raycast(groundCheck.position, Vector2.down, groundcheckDistancce, whereIsGround);
        isWall = Physics2D.Raycast(WallCheck.position, Vector2.right, WallCheckDistancee * facingdir, whereIsGround);
    }


    protected virtual void Update()
    {
        CollisionChecks();
    }
    public virtual void Flip()
    {
        facingdir = facingdir * -1;
        facingRig = !facingRig;
        //transform.Rotate(0, 180, 0);
        Vector3 scale = transform.localScale;
        scale.x *= -1;
        transform.localScale = scale;
    }
    protected virtual void OnDrawGizmos()
    {
        Gizmos.DrawLine(groundCheck.position, new Vector3(groundCheck.position.x, groundCheck.position.y - groundcheckDistancce));
        Gizmos.DrawLine(WallCheck.position, new Vector3(WallCheck.position.x + WallCheckDistancee * facingdir, WallCheck.position.y )); //翻转时检测线也跟着翻转，乘上facingdir
        Gizmos.DrawWireSphere(AttackCheck.position, AttackCheckRadius);
    }
    protected virtual void CheckAttackTargets()
    {
        Collider2D[] colliders = Physics2D.OverlapCircleAll(AttackCheck.position,AttackCheckRadius, attackTargetLayer);
        foreach (Collider2D col in colliders)
        {
            OnAttackHit(col);
        }
    }
    protected virtual void OnAttackHit(Collider2D target){   }
    public virtual void AttackOver() { }
    public virtual void GetDamage(float attackerFacingDir) { //加参数，攻击者方向
       this.attackerFacingDir = attackerFacingDir;                   // 先记下攻击者朝向
        fx.StartCoroutine("FlashFx");
        Debug.Log(gameObject.name + "was damaged");
        StartCoroutine("HitKnockBack");
            }
    protected virtual IEnumerator HitKnockBack()
    {
        isKnocked = true;
        RB.velocity = new Vector2(knockbackDir.x * attackerFacingDir, 0);
        yield return new WaitForSeconds(KnockBackDuration);
        isKnocked = false;
        RB.velocity = new Vector2(0,RB.velocity.y);
    }
    public virtual void GetStunned(float attackerFacingDir){    }
}
