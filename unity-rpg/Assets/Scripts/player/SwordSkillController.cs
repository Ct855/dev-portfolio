using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class SwordSkillController : MonoBehaviour
{
    [SerializeField] private float returnspeed = 12;
    private Animator anim;
    private Rigidbody2D rb;
    private CircleCollider2D cd;
    private player Player;
    private bool canRotate = true;
    private bool isReturning;
    private float sworddir;
    [Header("Spin Info")]
    private float MaxTravelDistance;
    private float SpinDuration;
    private float SpinTimer;
    private bool IsStopped;
    private bool IsSpining;
    private float damageTimer;
    private float damageCooldown;
    [Header("Pierce Info")]
    private int amountofpierce;
    [Header("Bounce Info")]
    private bool isBouncing ;
    [SerializeField] private float BouncingSpeed;
    private int amountofbouncing ;
    public List<Transform> enemyTarget;
    private int targetIndex;
    public void Awake()
    {

        rb = GetComponent<Rigidbody2D>();
        anim = GetComponentInChildren<Animator>();
        cd = GetComponent<CircleCollider2D>();
       

    }
    public void SetUpSword(Vector2 dir,float GravityScale,player _Player)
    {   Player = _Player;
        rb.velocity = dir;
        rb.gravityScale = GravityScale;
        sworddir = Player.facingdir;
        if(amountofpierce <= 0)
        anim.SetBool("Rotation", true);
    }
    public void ReturnSword()
    {
        rb.isKinematic = false;
        transform.parent = null;
        isReturning = true;
    }
    private void Update()
    {
        if (canRotate)
            transform.right = rb.velocity;
        if (isReturning)
        {
            transform.position = Vector2.MoveTowards(transform.position, Player.transform.position, returnspeed * Time.deltaTime);
            if (Vector2.Distance(transform.position, Player.transform.position) < 1)
            {
                Player.CatchSword();
            }
        }
        BounceLogic();
        SpinLogic();
    }

    private void SpinLogic()
    {
        if (IsSpining)
        {
            if (Vector2.Distance(Player.transform.position, transform.position) > MaxTravelDistance && !IsStopped)
            {
                StopWhenSpining();
            }
            if (IsStopped)
            {
                SpinTimer -= Time.deltaTime;
                if (SpinTimer < 0)
                {
                    isReturning = true;
                    IsSpining = false;
                }

                damageTimer -= Time.deltaTime;
                if (damageTimer < 0)
                {
                    damageTimer = damageCooldown;
                    Collider2D[] colliders = Physics2D.OverlapCircleAll(transform.position, 1, LayerMask.GetMask("Enemy"));
                    foreach (var hit in colliders)
                    {

                        hit.GetComponent<Enemy>()?.GetDamage(-sworddir);
                    }
                }
            }
        }
    }

    private void StopWhenSpining()
    {
        IsStopped = true;
        rb.constraints = RigidbodyConstraints2D.FreezePosition;
        SpinTimer = SpinDuration;
    }

    public void SetUpSpin(bool _isSpining , float _MaxTravelDis, float _SpinDuration,float hitcooldown)
    {
        IsSpining = _isSpining;
        MaxTravelDistance = _MaxTravelDis;
        SpinDuration = _SpinDuration;
        damageCooldown = hitcooldown;
    }
    
    public void SetUpPierce(int _amountofpierce)
    {
        amountofpierce = _amountofpierce;
    }
    private void BounceLogic()
    {
        if (isBouncing && enemyTarget.Count > 0)
        {
            transform.position = Vector2.MoveTowards(transform.position, enemyTarget[targetIndex].position, BouncingSpeed * Time.deltaTime);
            if (Vector2.Distance(transform.position, enemyTarget[targetIndex].position) < .1f)
            {
                enemyTarget[targetIndex].GetComponent<Enemy>().GetDamage(-sworddir);
                targetIndex++;
                amountofbouncing--;
                if (amountofbouncing <= 0)
                {
                    isBouncing = false;
                    isReturning = true;
                }
                if (targetIndex >= enemyTarget.Count)

                    targetIndex = 0;
            }
        }
    }

    public void SetUpBounce(bool _isBouncing,int amountofbounce)
    {
        isBouncing = _isBouncing;
        this.amountofbouncing = amountofbounce;
    }
    private void OnTriggerEnter2D(Collider2D collision)
    {
        if (isReturning)
        {
            return;
        }
        collision.GetComponent<Enemy>()?.GetDamage(-sworddir);
        if(collision.GetComponent<Enemy>() != null)
        {
            if(isBouncing && enemyTarget.Count <= 0)
            {
                Collider2D[] colliders = Physics2D.OverlapCircleAll(transform.position, 10, LayerMask.GetMask("Enemy"));
                foreach (var hit in colliders)
                {
                    if(hit.GetComponent<Enemy>() != null)
                    enemyTarget.Add(hit.transform);
                }
            }
        }
        StruckInto(collision);
    }
    private void StruckInto(Collider2D collision)
    {
        if(amountofpierce > 0 && collision.GetComponent<Enemy>() != null)
        {
            amountofpierce--;
            return;
        }
       else if (IsSpining)
        {
            StopWhenSpining();
            return;
        }
        canRotate = false;
        cd.enabled = false;
        rb.isKinematic = true;
        rb.constraints = RigidbodyConstraints2D.FreezeAll;
        if (isBouncing && enemyTarget.Count > 0) return;

        anim.SetBool("Rotation", false);
        transform.parent = collision.transform; 

    }
}
